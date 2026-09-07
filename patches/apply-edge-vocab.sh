#!/bin/bash
# apply-edge-vocab.sh — reaplica el vocabulario de aristas de Claudia a un graphify instalado.
#
# POR QUÉ EXISTE
# El schema de extracción de fábrica ofrece 7 relaciones pensadas para código
# (calls, implements, references, cites, conceptually_related_to, shares_data_with,
# semantically_similar_to). El grafo de Claudia NO es de código: son ~770 markdown de
# memoria cosidos con [[wikilinks]], donde lo que importa es cómo se relacionan las
# DECISIONES entre sí. Sin este parche el grafo queda en puro `references` y no se puede
# preguntar qué decisión contradice a cuál, ni cuál depende de cuál.
# Vocabulario cementado el 17-may-2026 en el CLAUDE.md del proyecto.
#
# CUÁNDO CORRERLO
# Después de CADA `graphify install`, `pip install`, o upgrade de versión — el install
# sobrescribe llm.py y se lleva el parche. Es la regla dura #3 de GRAPHIFY-CANONICO.md.
#
# 🩸 Este script se creó el 7-sep-2026 porque GRAPHIFY-CANONICO.md lo mencionaba por ruta
# desde agosto y NUNCA HABÍA EXISTIDO. El parche se venía aplicando a mano.
#
# Uso:  ./apply-edge-vocab.sh [ruta/a/llm.py]
#       sin argumento → el venv del cron, que es el que construye el grafo canónico.

set -uo pipefail

TARGET="${1:-/Users/usuario/Documents/Claudia/.graphify-venv/lib/python3.11/site-packages/graphify/llm.py}"

STOCK='"relation":"calls|implements|references|cites|conceptually_related_to|shares_data_with|semantically_similar_to"'
CLAUDIA='"relation":"supports|contradicts|depends_on|derived_from|part_of|preceded_by|followed_by|authored_by|tagged_with|related_to|rationale_for|references|cites|semantically_similar_to|calls|implements|conceptually_related_to|shares_data_with"'

if [ ! -f "$TARGET" ]; then
  echo "🔴 no existe: $TARGET"; exit 1
fi

# Idempotente: si ya está parchado, no toca nada y sale bien.
if grep -qF "$CLAUDIA" "$TARGET"; then
  echo "✅ ya parchado — $TARGET"; exit 0
fi

# Si no está ni el stock ni el nuestro, upstream cambió el schema: fallar RUIDOSO.
# Un parche que falla en silencio deja el grafo en vocabulario de fábrica sin que nadie
# se entere hasta que una consulta devuelve basura.
N=$(grep -cF "$STOCK" "$TARGET")
if [ "$N" -ne 1 ]; then
  echo "🔴 esperaba 1 ocurrencia del schema de fábrica y encontré $N."
  echo "   Upstream cambió llm.py. NO se parchó nada — revisar a mano antes de reconstruir."
  exit 2
fi

cp "$TARGET" "$TARGET.bak-$(date +%Y%m%d-%H%M%S)"
python3 - "$TARGET" "$STOCK" "$CLAUDIA" <<'PY'
import sys
p, stock, claudia = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(p).read()
assert s.count(stock) == 1
open(p, 'w').write(s.replace(stock, claudia, 1))
PY

if grep -qF "$CLAUDIA" "$TARGET"; then
  echo "✅ parchado — $TARGET"
  echo "   respaldo: $TARGET.bak-*"
else
  echo "🔴 el parche no quedó. Restaurar del .bak y revisar."; exit 3
fi
