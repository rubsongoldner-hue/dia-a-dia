# Widget do Dia a Dia na Tela de Início

Mostra, num relance, quantas pendências restam hoje e quais pedem atenção. É alimentado pelo
próprio app — não precisa de internet nem acorda sozinho. Ele atualiza sempre que você abre o
app; se ficar muitos dias sem abrir, o número mostrado é o da última vez.

Diferente do resto do projeto, criar o widget exige usar o Xcode de verdade (não dá para fazer
isso por linha de comando), porque é um "alvo" (target) novo dentro do projeto. São uns 10
minutos, uma vez só. Depois disso, `instalar-no-iphone.sh` continua funcionando normalmente e
não mexe mais nisso.

## 1. Criar o espaço de dados compartilhado (App Group)

O app principal e o widget são processos separados; esse é o jeito deles trocarem dados.

1. No Xcode, clique no projeto **App** na lateral esquerda, depois no alvo **App**.
2. Aba **Signing & Capabilities** → **+ Capability** → **App Groups**.
3. Clique em **+** e cadastre: `group.com.rubsongoldner.diaadia`
   (se você trocou o `appId` do app em `capacitor.config.json`, troque aqui também, mantendo o
   prefixo `group.`).
4. Deixe marcado. Funciona com Apple ID grátis (Personal Team).

## 2. Adicionar a ponte (o app grava, o widget lê)

1. No Finder, arraste a pasta **`app-ios/native-widget-bridge`** para dentro do grupo **App** no
   Xcode (clique com o botão direito em "App" → **Add Files to "App"...** e escolha a pasta).
2. Marque **Copy items if needed** e confirme que o alvo marcado é **App**.
3. Se o Xcode perguntar sobre um "Bridging Header" do Objective-C, aceite criar um.

## 3. Criar o alvo do widget

1. Menu **File → New → Target...**
2. Escolha **Widget Extension**, clique **Next**.
3. Nome do produto: **DiaADiaWidget**. **Desmarque** "Include Configuration App Intent" (não
   usamos configuração). Confirme.
4. Quando o Xcode perguntar se quer **ativar o esquema** ("Activate scheme?"), escolha **Activate**.
5. O Xcode cria um arquivo `DiaADiaWidget.swift` de exemplo dentro da nova pasta `DiaADiaWidget/`.
   **Apague o conteúdo dele** e substitua pelo conteúdo de **`app-ios/widget/DiaADiaWidget.swift`**
   (deste repositório) — ou apague o arquivo de exemplo e arraste o nosso no lugar.
6. Clique no alvo **DiaADiaWidget** (o novo, não o "App") → **Signing & Capabilities** →
   **+ Capability** → **App Groups** → marque o mesmo grupo: `group.com.rubsongoldner.diaadia`.
7. Ainda no alvo **DiaADiaWidget**, aba **General** → **Minimum Deployments** → troque para
   **iOS 17.0** (o widget usa a aparência de fundo mais atual, do iOS 17 em diante).

## 4. Testar

1. No topo do Xcode, escolha o esquema **App** (não o do widget) e rode no seu iPhone.
2. Abra o app uma vez, para ele gravar o primeiro resumo.
3. No iPhone: toque e segure a Tela de Início → **+** no canto → procure **Dia a Dia** → escolha
   o tamanho pequeno ou médio → **Adicionar Widget**.
4. Se aparecer "Abra o app para carregar suas pendências", é só abrir o app uma vez.

## Bom saber

- O widget não lê a Agenda Google nem os lembretes — só o que já está no seu dia de hoje dentro
  do app.
- Tocar no widget abre o app normalmente.
- Se mais adiante você quiser o widget também na Tela Bloqueada (`accessoryCircular` /
  `accessoryRectangular`), é só pedir — dá para acrescentar no mesmo arquivo.
