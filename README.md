# vigia

Confere de fora, a cada 30 minutos, se os sites estão no ar e se os backups dos
bancos estão em dia. Quando algo falha, o GitHub manda e-mail.

- `sites.txt`: os sites. `scripts/sites.sh` tenta até 6 vezes, 1 minuto entre
  elas, e diz se o servidor inteiro caiu ou só um app.
- `backups.txt`: as rotas públicas de status do backup (só datas e números).
  Reprovam se o último envio bom para fora do servidor tiver mais de 30 horas.
- `manter-vivo.yml`: commit vazio todo mês, porque o GitHub desliga os
  agendamentos de repositório público parado há 60 dias.

Público de propósito: em repositório público o Actions não gasta a cota dos
privados. Não ponha segredo nenhum aqui.

Rodar à mão: `TENTATIVAS=2 ESPERA=5 scripts/sites.sh` e `scripts/backups.sh`.
