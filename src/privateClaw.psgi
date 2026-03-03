#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
use PDL;
use PDL::NiceSlice;
use Digest::SHA;
use JSON::XS;

# privateClaw | Sovereign Privacy Substrate | High-Precision Engine
my $dims = 128;

# Load RADIANT dictionaries for names
my $radiant_path = $ENV{RADIANT} // "$ENV{HOME}/projects/radiant";
my $fnames_file = "$radiant_path/SHIFT/cached/qmDict/fnames.txt";
my $lnames_file = "$radiant_path/SHIFT/cached/qmDict/lnames.txt";

my %fnames_hash = ();
my %lnames_hash = ();

if (-f $fnames_file) {
    open my $fh, '<', $fnames_file or warn "Could not open $fnames_file: $!";
    while (<$fh>) { chomp; $fnames_hash{lc($_)} = 1; }
    close $fh;
}

if (-f $lnames_file) {
    open my $fh, '<', $lnames_file or warn "Could not open $lnames_file: $!";
    while (<$fh>) { chomp; $lnames_hash{lc($_)} = 1; }
    close $fh;
}

my %basis_labels = (
    1 => 'quantity', 2 => 'individual', 3 => 'digital-id',
    4 => 'official-record', 5 => 'financial-acc', 6 => 'ref-date',
    7 => 'location', 8 => 'credential', 9 => 'description'
);

my %decoys = (
    'individual' => [qw(Marcel Angelica Roland Susan Thomas Beatrice Victor Julian)],
    'location'   => [qw(Epalinges Gland Marseille Lyon Austin Zurich London Berlin)],
    'ref-date'   => [qw(January February March April May June July August)],
    'description'=> [qw(Alpha Beta Gamma Delta Sigma Omega Zeta Epsilon)],
    'financial-acc' => [qw(FR77-0000 GB11-2222 DE33-4444 US55-6666)]
);

sub get_vector {
    my ($word, $dims) = @_;
    my $v = zeroes($dims);
    my $hash = Digest::SHA::sha256(lc($word));
    # Use 'n*' for Big-Endian 16-bit to match JavaScript
    my @indices = unpack("n*", $hash);
    for (0..4) { $v($indices[$_] % $dims) += 1.0; }
    my $norm = sqrt(($v**2)->sum);
    return $norm > 0 ? $v / $norm : $v;
}

sub get_entropy {
    my $w = shift; my $len = length($w); return 0 if $len < 3;
    my %f; $f{$_}++ for split('', lc($w));
    my $ent = 0; foreach my $c (keys %f) { my $p = $f{$c}/$len; $ent -= $p*log($p)/log(2); }
    return $ent * log($len + 1);
}

my %gravity = (
    'met' => 2, 'undersign' => 2, 'living' => 7, 'in' => 7, 'at' => 7,
    'record' => 18, 'iban' => 5, 'id' => 4, 'phone' => 16, 'project' => 9
);

my $app = sub {
    my $env = shift;
    my $path = $env->{PATH_INFO} // '/';

    if ($path eq '/') {
        if (open my $fh, '<', '/home/michelc/drafts/privateClaw/index.html') {
            return [200, ['Content-Type' => 'text/html'], [do { local $/; <$fh> }]];
        }
    }

    if ($path eq '/api/shield') {
        my $content_raw = '';
        $env->{'psgi.input'}->read($content_raw, $env->{CONTENT_LENGTH} // 0);
        my $data = decode_json($content_raw);
        my $text = $data->{content} // '';

        my @tokens = split(/(\s+|,|\.|&|\(|\)|:)/, $text);
        my $shadow = ""; my $decoy_view = "";
        my %entities = (); my %manifold_set = ();
        my $prev_t = "";

        foreach my $t (@tokens) {
            $manifold_set{lc($t)} = 1 if length($t) > 1;
            if ($t =~ /^[\s\(\)\.,:&:]+$/) { $shadow .= $t; $decoy_view .= $t; next; }
            
            my $e = get_entropy($t);
            my $is_name = ($fnames_hash{lc($t)} or $lnames_hash{lc($t)});
            
            # Use Shannon entropy OR Dictionary match OR heuristics (Caps/Digits)
            if ($e > 4.2 || $t =~ /^[A-Z]/ || $t =~ /[0-9]/ || $is_name) {
                my $v_raw = get_vector($t, $dims);
                my $v_shifted = $v_raw->copy;
                
                if (my $bias_id = $gravity{lc($prev_t)}) {
                    my $v_bias = get_vector($basis_labels{$bias_id}, $dims);
                    $v_shifted = ($v_raw * 0.6) + ($v_bias * 0.4);
                }

                my $vec_bytes = ${$v_shifted->get_dataref};
                my $uid = substr(Digest::SHA::sha256_hex($vec_bytes), 0, 5);

                my $best_id = 2; my $min_dist = 999;
                foreach my $id (keys %basis_labels) {
                    my $v_b = get_vector($basis_labels{$id}, $dims);
                    my $dist = sqrt((($v_shifted - $v_b)**2)->sum);
                    if ($dist < $min_dist) { $min_dist = $dist; $best_id = $id; }
                }

                my $label = $basis_labels{$best_id};
                my $v_basis = get_vector($label, $dims);
                my $residual = $v_raw - $v_basis;
                my $residual_norm = sqrt(($residual**2)->sum);
                
                # Calculate decoy word
                my $cluster = $decoys{$label} // $decoys{'description'};
                my $decoy_word = $cluster->[hex($uid) % scalar(@$cluster)];
                
                # Calculate distance PII to decoy
                my $v_decoy = get_vector($decoy_word, $dims);
                my $dist_pii_to_decoy = sqrt((($v_raw - $v_decoy)**2)->sum);

                $shadow .= "[$label-$uid]";
                $entities{$uid} = {
                    label => $label,
                    residual_vector => [ $residual->list ],
                    residual_norm => $residual_norm,
                    distance_to_archetype => $min_dist,
                    shannon_entropy => $e,
                    id => $uid,
                    distance_pii_to_decoy => $dist_pii_to_decoy,
                    is_dictionary_match => $is_name ? 1 : 0
                };

                $decoy_view .= "$decoy_word*";
            } else {
                $shadow .= $t;
                $decoy_view .= $t;
            }
            $prev_t = $t if $t !~ /^\s+$/;
        }

        return [200, ['Content-Type' => 'application/json'], [encode_json({
            shadow   => $shadow,
            decoy    => $decoy_view,
            entities => \%entities,
            manifold => [ keys %manifold_set ]
        })]];
    }
    return [404, ['Content-Type' => 'text/plain'], ["Not Found"]];
};

$app;
