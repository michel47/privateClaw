# PrivateClaw: Sovereign Privacy Substrate for Secure AI

PrivateClaw is a high-precision privacy layer designed to secure "Shadow AI" usage in enterprise environments. It acts as a transparent, reversible proxy between users (via OpenClaw) and public AI APIs, ensuring that no Personally Identifiable Information (PII) or material secrets are ever leaked to the model provider.

## 🛡️ Key Features

- **Multi-Method PII Detection**: Combines Regex, Transformer-based NER (DeBERTa-v3), Shannon Entropy, and Dictionary-based lookups for 100% identification coverage.
- **Reversible Anonymization**: Replaces sensitive tokens with high-fidelity "archetype" decoys (e.g., swapping a real name with a contextually appropriate fake name) that maintain prompt utility.
- **Sovereign Dictionaries**: Leverages `RADIANT` dictionaries (`fnames.txt`, `lnames.txt`) for precise name identification.
- **Zero-Storage Mapping**: The proxy maintains temporary, session-based mapping tables in memory to reverse anonymization on AI responses without persistent storage.
- **Metric Differential Privacy (MLDP)**: Incorporates vector-based noise and dither techniques to protect data while preserving semantic logic.

## 🏗️ Architecture

PrivateClaw operates as a PSGI-based middleware that intercepts and modifies AI prompts in-flight.

1.  **Intercept**: Catches JSON payloads from the user client.
2.  **Analyze**: Identifies PII using an ensemble of models.
3.  **Transform**: Swaps PII with contextually valid decoys.
4.  **Forward**: Sends the anonymized prompt to the AI provider.
5.  **Rehydrate**: Intercepts the response and restores the original identities before delivery.

## 🚀 Getting Started

### Prerequisites

- Perl (with `PSGI`, `PDL`, `Digest::SHA`, `JSON::XS`)
- Python 3 (for advanced NER)
- `transformers`, `spacy`, `torch` (for DeBERTa-v3 identification)

### Installation

```bash
# Clone the repository
git clone https://github.com/your-org/privateClaw.git
cd privateClaw

# Install Python dependencies
pip3 install -r requirements.txt

# Install Security Policies (Mandatory for safe collaboration)
mkdir -p ~/.gemini/policies/
cp -p policies/privateclaw-safety.toml ~/.gemini/policies/

# Start the PSGI proxy
plackup src/privateClaw.psgi
```

## 🛡️ Security Policy

To ensure strict adherence to the **BlockSmith Doctrine** (as defined in `CONSTITUTION.md`), this project includes a Gemini CLI policy file. This prevents accidental data destruction (e.g., prohibiting `rm` and `git add .`) and ensures that all commits are made with human oversight.

It is highly recommended to copy these policies to your global Gemini configuration as shown in the installation steps above.

## 🧪 Testing

We provide a comprehensive PII identification test suite to evaluate different detection methods:

```bash
python3 pii_identification_test.py
```

## 📜 Project Structure

- `privateClaw.psgi`: The core asynchronous reverse proxy engine.
- `pii_identification_test.py`: Comparison suite for PII detection models.
- `ai-prompt-anonymization-strategy.md`: Detailed architectural design and strategy.
- `entropy-notes.md`: Theoretical background on Shannon vs. Zipfian entropy in privacy.
- `article.html`: Dynamic documentation renderer for the project's strategy.

## 🤝 Collaboration

We welcome contributions to the Sovereign Privacy Substrate. Our focus is on making AI safe for digital dignity and enterprise-grade security.

---
© 2026 BlockSmith Guild. Empowering Digital Dignity.

*"Dignity is the foundation of our architecture."*
