#!/usr/bin/env bash
# Confere todos os sites de sites.txt. Sai com 1 se algum continuar fora depois
# da janela de tentativas, e escreve o resumo em $GITHUB_STEP_SUMMARY.
#
# Por que tanta tolerância: a rota GitHub (EUA) -> Hostinger (Brasil) engasga
# por minutos com o site perfeitamente no ar (o vigia antigo do Atomatiza deu
# dezenas de alarmes falsos assim em ago/2026). Alarme que mente vira e-mail
# apagado sem ler. Então: até 6 tentativas com 60 s entre elas, e a SEGUNDA
# OPINIÃO — se outro site do mesmo servidor responde, a rota está boa e não
# adianta esperar mais.
set -uo pipefail
cd "$(dirname "$0")/.."

TENTATIVAS=${TENTATIVAS:-6}
ESPERA=${ESPERA:-60}
RESUMO=${GITHUB_STEP_SUMMARY:-/dev/null}

# -L: várias raízes redirecionam (307 -> /inicio). Sem seguir, o site "falha"
# estando no ar. O código de saída do curl separa as histórias: 28 é timeout,
# 6/7 é DNS ou conexão recusada, 0 com HTTP != 2xx/3xx é o servidor respondendo mal.
bater() {
  local codigo saida
  codigo=$(curl -sL -o /dev/null -w "%{http_code}" --max-time 60 "$1") && saida=0 || saida=$?
  echo "${codigo:-000} $saida"
}
bom() { [[ "$1" =~ ^[23][0-9][0-9]$ ]]; }

declare -A url grupo estado
nomes=()
while IFS='|' read -r n u g; do
  n=$(echo "$n" | xargs); u=$(echo "$u" | xargs); g=$(echo "$g" | xargs)
  [[ -z "$n" || "$n" == \#* ]] && continue
  nomes+=("$n"); url[$n]=$u; grupo[$n]=$g
done < sites.txt

pendentes=("${nomes[@]}")
for t in $(seq 1 "$TENTATIVAS"); do
  falhos=()
  for n in "${pendentes[@]}"; do
    read -r c s <<< "$(bater "${url[$n]}")"
    if bom "$c"; then
      [ "$t" = 1 ] || echo "$n voltou na tentativa $t (HTTP $c)"
      estado[$n]="ok"
    else
      estado[$n]="HTTP $c (curl $s)"; falhos+=("$n")
      echo "tentativa $t: $n -> ${estado[$n]}"
    fi
  done
  [ "${#falhos[@]}" = 0 ] && break
  # Segunda opinião: algum site do mesmo grupo de cada falho respondeu?
  # Se todos os falhos têm um vizinho de pé, a rota até o servidor funciona:
  # dá mais UMA chance (soluço de um app) e encerra a janela.
  todos_com_vizinho=1
  for n in "${falhos[@]}"; do
    viz=0
    for m in "${nomes[@]}"; do
      [ "$m" != "$n" ] && [ "${grupo[$m]}" = "${grupo[$n]}" ] && [ "${estado[$m]:-}" = ok ] && viz=1
    done
    [ "$viz" = 1 ] || todos_com_vizinho=0
  done
  pendentes=("${falhos[@]}")
  if [ "$todos_com_vizinho" = 1 ] && [ "$t" -ge 2 ]; then break; fi
  [ "$t" = "$TENTATIVAS" ] || sleep "$ESPERA"
done

{
  echo "## Sites"
  echo "| site | resultado |"; echo "|---|---|"
  for n in "${nomes[@]}"; do
    if [ "${estado[$n]}" = ok ]; then echo "| $n | ok |"; else echo "| **$n** | **FORA: ${estado[$n]}** |"; fi
  done
} >> "$RESUMO"

fora=()
for n in "${nomes[@]}"; do [ "${estado[$n]}" = ok ] || fora+=("$n"); done
if [ "${#fora[@]}" = 0 ]; then echo "todos os ${#nomes[@]} sites no ar"; exit 0; fi

echo
echo "FORA DO AR: ${fora[*]}"
vivos=0; for n in "${nomes[@]}"; do [ "${estado[$n]}" = ok ] && vivos=$((vivos+1)); done
if [ "$vivos" -gt 0 ]; then
  echo "=> Outros $vivos sites do mesmo servidor responderam: o servidor está de pé,"
  echo "   o problema é do(s) app(s) acima (olhar o journalctl da unit de cada um)."
else
  echo "=> NENHUM site respondeu: ou o servidor inteiro caiu, ou a rota GitHub->Brasil"
  echo "   está fora. Abra um site no celular (4G) antes de tratar como queda."
fi
exit 1
