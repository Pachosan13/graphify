#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Vocabulario semántico de aristas — parche re-aplicable de Pacho / Level 5
#
# QUÉ HACE: amplía el vocabulario de relaciones de graphify más allá del set
# por defecto (que es code-centric) para que sirva sobre CORPUS DE CONOCIMIENTO
# — memoria, decisiones, briefs de cliente — y no solo sobre repos de código.
# Agrega: supports · contradicts · depends_on · derived_from · part_of ·
# preceded_by · followed_by · authored_by · tagged_with · related_to · rationale_for
#
# ORIGEN: pachosan13@f046579 (v2) -> be3b814 (v8, 8-jun-2026).
# `graphify install` PISA estos archivos en cada actualización -> volver a correr esto.
#
# USO:  bash ~/Documents/Claudia/graphify/patches/apply-edge-vocab.sh
# Es IDEMPOTENTE: si ya está aplicado, no hace nada.
# ---------------------------------------------------------------------------
set -euo pipefail

SPEC="$HOME/.claude/skills/graphify/references/extraction-spec.md"
LLM="$(python3 - <<'PY'
import glob, os
c = glob.glob(os.path.expanduser(
    '~/.local/share/uv/tools/graphifyy/lib/python*/site-packages/graphify/llm.py'))
print(c[0] if c else '')
PY
)"

NEW_ENUM='supports|contradicts|depends_on|derived_from|part_of|preceded_by|followed_by|authored_by|tagged_with|related_to|rationale_for|references|cites|semantically_similar_to|calls|implements|conceptually_related_to|shares_data_with'

read -r -d '' VOCAB_BLOCK <<'BLOCK' || true
CONTROLLED EDGE VOCABULARY (pick the most specific that applies — `related_to` is fallback, avoid it when something more specific fits):
- supports — A reinforces, backs up, or provides evidence for B (claim <- evidence, decision <- rationale)
- contradicts — A opposes, refutes, or conflicts with B (decision vs. counter-evidence; rule vs. exception)
- depends_on — A requires B to be true / to function / to exist (decision depends on assumption; feature depends on infra)
- derived_from — A was generated, extracted, or inspired by B (summary derived from doc; pattern derived from incident)
- part_of — A is a structural component of B (feature part of product; tactic part of strategy)
- preceded_by / followed_by — A came before / after B in time or order
- authored_by — A was created or written by B (post authored_by person; doc authored_by author)
- tagged_with — A is categorized/tagged with concept B (topic, theme, label)
- related_to — generic association; use ONLY when none of the above fit
- rationale_for — B explains WHY A exists or was decided (rationale node -> concept it explains)
- references / cites — A explicitly references or cites B (citation, "see section 3.2", hyperlink)
- semantically_similar_to — A and B solve the same problem without a structural link (non-obvious cross-file, INFERRED, 0.6-0.95)
- calls / implements / conceptually_related_to / shares_data_with — code/legacy edges; AST already covers calls/imports, do not duplicate
BLOCK

export NEW_ENUM VOCAB_BLOCK

patch_file() {
  local path="$1" want_block="$2"
  [ -f "$path" ] || { echo "  ⚠️  no existe: $path"; return 1; }
  WANT_BLOCK="$want_block" TARGET="$path" python3 - <<'PY'
import os, re, sys

path      = os.environ['TARGET']
new_enum  = os.environ['NEW_ENUM']
want_block= os.environ['WANT_BLOCK'] == '1'
block     = os.environ['VOCAB_BLOCK']

src = open(path, encoding='utf-8').read()
orig = src
changed = []

# 1) enum de relaciones en el schema de edges (NO tocar el de hyperedges)
def swap(m):
    inner = m.group(1)
    if 'participate_in' in inner:          # hyperedges: dejar quieto
        return m.group(0)
    if inner == new_enum:
        return m.group(0)
    return '"relation":"%s"' % new_enum

src, n = re.subn(r'"relation":"([^"]*)"', swap, src)
if src != orig:
    changed.append('enum')

# 2) bloque de vocabulario antes de la línea del schema
if want_block and 'CONTROLLED EDGE VOCABULARY' not in src:
    anchor = 'Generate the extraction JSON matching this schema exactly:\n'
    if anchor in src:
        src = src.replace(anchor, anchor + block + '\n\n', 1)
        changed.append('bloque')
    else:
        print('  ⚠️  anclaje no encontrado, bloque NO insertado')

if src != open(path, encoding='utf-8').read():
    open(path, 'w', encoding='utf-8').write(src)
    print('  ✅ %s  (%s)' % (os.path.basename(path), ', '.join(changed) or 'sin cambios'))
else:
    print('  ⏭️  %s ya estaba aplicado' % os.path.basename(path))
PY
}

echo "Re-aplicando vocabulario semántico de aristas…"
patch_file "$SPEC" 1
[ -n "$LLM" ] && patch_file "$LLM" 0 || echo "  ⚠️  llm.py no encontrado en el venv de uv"
echo "Listo."
