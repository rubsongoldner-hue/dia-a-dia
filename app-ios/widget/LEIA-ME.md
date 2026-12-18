# Widget do Dia a Dia (Tela de Início do iPhone)

Mostra as tarefas de hoje (pequeno, médio e grande). Ele lê os dados direto do seu Google Drive,
pelo mesmo script da sincronização, e se atualiza sozinho a cada ~30 minutos e logo depois da meia-noite.

## Como colocar no projeto do iPhone

1. Crie `app-ios/widget/config.local.json` (fica só no seu Mac, não vai para o GitHub):

       { "url": "https://script.google.com/macros/s/.../exec", "key": "<chave>" }

   É o código de conexão do app (Ajustes > Google Drive > Copiar código): a parte antes do `#` é a url, a depois é a key.
2. Rode `npm run sync` em `app-ios` e depois `python3 widget/instalar-widget.py`.
   O script copia o widget para `ios/App/DiaADiaWidget` e acrescenta o alvo ao projeto do Xcode.
   Pode rodar de novo quando quiser; se o projeto for recriado (`cap add ios`), rode outra vez.
3. Compile e instale o app normalmente. No iPhone: toque e segure a Tela de Início > Editar > Adicionar Widget > Dia a Dia.

A pasta `native-widget-bridge` é de uma versão antiga (que dependia de App Group) e não é mais usada.
