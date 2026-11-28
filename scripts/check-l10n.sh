#!/bin/bash
# Fails if any language in Resources/*.lproj is missing a key from Sources/BluePair/L10n.swift
# (or has a stale key), if a .strings file is malformed, or if a translation's format specifiers
# (%@, %d, %08x…) differ from the English default.
set -euo pipefail
cd "$(dirname "$0")/.."

SRC=Sources/BluePair/L10n.swift
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# key<TAB>english default
grep -Eo 'localized: "[^"]+", defaultValue: "[^"]*"' "$SRC" \
    | sed -E 's/localized: "([^"]+)", defaultValue: "(.*)"/\1	\2/' | sort > "$TMP/en.tsv"
cut -f1 "$TMP/en.tsv" > "$TMP/keys"
[[ -s "$TMP/keys" ]] || { echo "No keys found in $SRC"; exit 1; }
DUP=$(uniq -d "$TMP/keys"); [[ -z "$DUP" ]] || { echo "Duplicate keys in $SRC: $DUP"; exit 1; }

specs() { grep -Eo '%[0-9]*[@dsuxX]' <<<"$1" | tr '\n' ' ' || true; }

FAIL=0
for f in Resources/*.lproj/Localizable.strings; do
    lang=$(basename "$(dirname "$f")" .lproj)
    plutil -lint -s "$f" || { echo "✗ $f is malformed"; FAIL=1; continue; }
    [[ "$lang" == en ]] && continue   # English comes from defaultValue
    plutil -convert json -o "$TMP/$lang.json" "$f"
    python3 -c 'import json,sys; [print(f"{k}\t{v}") for k,v in sorted(json.load(open(sys.argv[1])).items())]' \
        "$TMP/$lang.json" > "$TMP/$lang.tsv"
    cut -f1 "$TMP/$lang.tsv" > "$TMP/$lang.keys"

    missing=$(comm -23 "$TMP/keys" "$TMP/$lang.keys")
    stale=$(comm -13 "$TMP/keys" "$TMP/$lang.keys")
    [[ -z "$missing" ]] || { echo "✗ $lang missing:"; sed 's/^/    /' <<<"$missing"; FAIL=1; }
    [[ -z "$stale" ]]   || { echo "✗ $lang has keys not in $SRC:"; sed 's/^/    /' <<<"$stale"; FAIL=1; }

    while IFS=$'\t' read -r key en; do
        tr=$(awk -F'\t' -v k="$key" '$1==k {print $2}' "$TMP/$lang.tsv")
        [[ -z "$tr" ]] && continue
        if [[ "$(specs "$en")" != "$(specs "$tr")" ]]; then
            echo "✗ $lang $key: format specifiers differ ('$en' vs '$tr')"; FAIL=1
        fi
    done < "$TMP/en.tsv"
    [[ $FAIL == 0 ]] && echo "✓ $lang: $(wc -l < "$TMP/$lang.keys" | tr -d ' ') strings"
done
exit $FAIL
