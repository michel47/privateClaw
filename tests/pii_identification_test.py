import yaml
import re
import math
import spacy
from transformers import pipeline
import pandas as pd
import warnings
import os

# Suppress warnings
warnings.filterwarnings("ignore")

# Load test prompts
with open('test.prompts.yml', 'r') as f:
    test_data = yaml.safe_load(f)

# --- Dictionary-based Identification ---
# Use the specified dictionaries for names
fnames_path = os.path.expanduser("~/projects/radiant/SHIFT/cached/qmDict/fnames.txt")
lnames_path = os.path.expanduser("~/projects/radiant/SHIFT/cached/qmDict/lnames.txt")

def load_names(path):
    if os.path.exists(path):
        with open(path, 'r') as f:
            return set(line.strip().lower() for line in f if line.strip())
    return set()

fnames = load_names(fnames_path)
lnames = load_names(lnames_path)
print(f"Loaded {len(fnames)} first names and {len(lnames)} last names.")

def identify_pii_dictionary(text):
    tokens = re.split(r'(\s+|,|\.|&|\(|\)|:)', text)
    matches = []
    for t in tokens:
        if not t or re.match(r'^[\s\(\)\.,:&:]+$', t): continue
        t_clean = t.lower()
        if t_clean in fnames:
            matches.append({'original': t, 'archetype': 'FIRSTNAME', 'method': 'Dictionary'})
        elif t_clean in lnames:
            matches.append({'original': t, 'archetype': 'LASTNAME', 'method': 'Dictionary'})
    return matches

# 1. Regex-based identification
def identify_pii_regex(text):
    patterns = {
        'EMAIL': r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b',
        'DATE': r'\b\d{4}-\d{2}-\d{2}\b',
        'PHONE': r'\b\d{3}[-.]?\d{3}[-.]?\d{4}\b'
    }
    matches = []
    for label, pattern in patterns.items():
        for match in re.finditer(pattern, text):
            matches.append({'original': match.group(), 'archetype': label, 'method': 'Regex'})
    return matches

# 2. Spacy-based NER
try:
    nlp_spacy = spacy.load("en_core_web_sm")
except:
    os.system("python3 -m spacy download en_core_web_sm > /dev/null 2>&1")
    nlp_spacy = spacy.load("en_core_web_sm")

def identify_pii_spacy(text):
    doc = nlp_spacy(text)
    matches = []
    for ent in doc.ents:
        matches.append({'original': ent.text, 'archetype': ent.label_, 'method': 'Spacy'})
    return matches

# 3. Transformer-based NER (DeBERTa-v3 xsmall)
print("Loading DeBERTa-v3 xsmall model... (this might take a moment)")
try:
    pii_pipeline = pipeline("ner", model="mukuls9971/pii-deberta-v3-xsmall", aggregation_strategy="simple")
except Exception as e:
    print(f"Error loading DeBERTa model: {e}")
    pii_pipeline = None

def identify_pii_deberta(text):
    if not pii_pipeline:
        return []
    results = pii_pipeline(text)
    matches = []
    for res in results:
        matches.append({'original': res['word'], 'archetype': res['entity_group'], 'method': 'DeBERTa-xsmall'})
    return matches

# 4. Entropy-based identification (Shannon Entropy)
def get_entropy(word):
    if len(word) < 3: return 0
    f = {}
    for c in word.lower():
        f[c] = f.get(c, 0) + 1
    ent = 0
    for c in f:
        p = f[c] / len(word)
        ent -= p * math.log2(p)
    return ent * math.log2(len(word) + 1)

def identify_pii_entropy(text):
    tokens = re.split(r'(\s+|,|\.|&|\(|\)|:)', text)
    matches = []
    for t in tokens:
        if not t or re.match(r'^[\s\(\)\.,:&:]+$', t): continue
        e = get_entropy(t)
        if e > 4.2:
            matches.append({'original': t, 'archetype': 'RANDOM/HIGH-ENTROPY', 'method': 'Entropy', 'score': round(e, 2)})
    return matches

# Run tests
all_results = []

for test in test_data['tests']:
    prompt = test['prompt']
    print(f"\n--- Testing: {test['name']} ---")
    print(f"Prompt: {prompt}")
    
    results = []
    results.extend(identify_pii_dictionary(prompt)) # New method
    results.extend(identify_pii_regex(prompt))
    results.extend(identify_pii_spacy(prompt))
    results.extend(identify_pii_deberta(prompt))
    results.extend(identify_pii_entropy(prompt))
    
    for res in results:
        res['test_name'] = test['name']
        all_results.append(res)
        print(f"[{res['method']}] Found: '{res['original']}' as {res['archetype']}")

# Create a summary table
df = pd.DataFrame(all_results)
if not df.empty:
    summary = df.groupby(['test_name', 'original', 'archetype', 'method']).size().reset_index(name='count')
    print("\nSummary Table:")
    print(summary.to_string(index=False))
    df.to_csv('pii_identification_results.csv', index=False)
    print("\nResults saved to 'pii_identification_results.csv'")
else:
    print("\nNo PII identified in any of the tests.")
