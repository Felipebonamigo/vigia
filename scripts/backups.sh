#!/usr/bin/env bash
# Confere as rotas de status do backup de backups.txt. A rota responde 200 só com
# backup bom fora do servidor há menos de 30 h; qualquer outra coisa é alarme.
# Rede engasgada não é backup velho: até 3 tentativas antes de reprovar.
set -uo pipefail
cd "$(dirname "$0")/.."
RESUMO=${GITHUB_STEP_SUMMARY:-/dev/null}
falhou=0
echo "## Backups" >> "$RESUMO"
while IFS='|' read -r n u; do
  n=$(echo "$n" | xargs); u=$(echo "$u" | xargs)
  [[ -z "$n" || "$n" == \#* ]] && continue
  for t in 1 2 3; do
    corpo=$(curl -s --max-time 60 -w '\n%{http_code}' "$u") || corpo=$'\n000'
    codigo=${corpo##*$'\n'}; corpo=${corpo%$'\n'*}
    [ "$codigo" = 200 ] && break
    [ "$codigo" = 503 ] && break   # resposta de verdade: o backup está velho ou falhou
    [ "$t" = 3 ] || sleep 60
  done
  echo "$n: HTTP $codigo $corpo"
  if [ "$codigo" = 200 ]; then
    echo "- $n: ok — \`$corpo\`" >> "$RESUMO"
  else
    echo "- **$n: ALARME (HTTP $codigo)** — \`$corpo\`" >> "$RESUMO"; falhou=1
  fi
done < backups.txt
[ "$falhou" = 0 ] || echo "=> Backup sem envio bom há mais de 30 h (ou rota fora). Ver docs/backup.md do sistema."
exit "$falhou"
