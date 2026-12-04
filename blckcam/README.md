# BlckCam

App de iPhone para **escanear ambientes com o LiDAR**, gerar **planta baixa** e **testar novas cores** nas paredes, no piso e nos móveis.
A especificação completa está em [`../docs/01-engenharia-reversa-polycam.md`](../docs/01-engenharia-reversa-polycam.md).

## O que a versão 0.1 (Fase 1) faz

- **Projetos e cômodos:** organize os scans por projeto (ex.: "Apartamento" → Sala, Quarto, Cozinha).
- **Scan de cômodo** com o RoomPlan da Apple: paredes, portas, janelas e móveis, com dicas na tela.
- **Visualizador 3D:** gire com um dedo, use pinça para zoom e toque numa superfície para selecioná-la.
- **Trocar cores:** paleta de tintas e acabamentos, mais um seletor livre de cor. Há "Aplicar em todas as paredes" e "Restaurar".
- **Opções de cor (variações):** "Original", "Opção 2"…, para comparar visuais. Pressione o chip para renomear, duplicar ou excluir.
- **Medir:** toque em dois pontos do modelo para ver a distância.
- **Planta 2D:** paredes com medidas, portas com abertura, janelas, móveis e área do cômodo.
- **Exportar:** planta em PDF ou PNG, modelo 3D colorido em USDZ (abre em realidade aumentada) ou OBJ (SketchUp/Blender), e o scan original.
- Tudo fica salvo **no próprio iPhone**, sem conta e sem servidor. Os arquivos também aparecem no app Arquivos.

Requer **iPhone com LiDAR** (12 Pro ou mais novo, linha Pro) e **iOS 17+**.

## Estrutura

```
blckcam/
├── project.yml            # definição do projeto (XcodeGen gera o .xcodeproj)
└── BlckCam/
    ├── App/               # entrada do app e navegação
    ├── Theme/             # cores, fontes e componentes do visual Blck
    ├── Model/             # Project, RoomScan, Variation e o armazenamento local
    ├── Geometry/          # converte o scan do RoomPlan em planta 2D e cena 3D
    ├── Features/          # telas: Home, Projeto, Captura, Cômodo, Planta, Exportar
    └── Resources/         # ícone, fonte Urbanist (licença OFL)
```

## Como o app chega no iPhone (sem Mac)

O código é compilado em Macs na nuvem:

1. **GitHub Actions** (`.github/workflows/blckcam-build.yml`): a cada push, confere se o app compila.
2. **Codemagic** (`codemagic.yaml`): compila, assina e envia ao **TestFlight**. Você instala pelo app TestFlight no iPhone.

### Publicar no iPhone: passo a passo (feito uma vez só)

1. **Apple Developer Program:** inscreva-se em developer.apple.com/programs (US$ 99/ano). A aprovação pode levar de algumas horas a 2 dias.
2. **Registrar o identificador do app:** em developer.apple.com → Certificates, Identifiers & Profiles → Identifiers → **+** → App IDs → App. Use o Bundle ID `com.blckmk.blckcam` (explícito).
3. **Criar o app no App Store Connect:** em appstoreconnect.apple.com → Apps → **+** → Novo app. Escolha iOS, o nome "BlckCam" (se já existir na loja, use outro, como "BlckCam 3D"), o Bundle ID acima e qualquer SKU (ex.: `blckcam`).
4. **Chave de API:** em App Store Connect → Usuários e Acesso → Integrações → App Store Connect API → **+**, com acesso **App Manager**. Baixe o arquivo `.p8` (só dá para baixar uma vez) e anote o **Issuer ID** e o **Key ID**.
5. **Codemagic:** crie a conta em codemagic.io entrando com o GitHub e adicione o repositório `Michael-Borges`.
   - Em Team settings → Integrations → **Developer Portal** → Connect, crie a chave com o nome exato **`BlckCam ASC`** e informe o Issuer ID, o Key ID e o `.p8`.
   - Em Team settings → Code signing identities → iOS certificates → **Generate certificate**, gere um certificado do tipo *Apple Distribution*.
6. **TestFlight:** em App Store Connect → seu app → TestFlight → Teste interno, crie um grupo e adicione o seu e-mail. Instale o app **TestFlight** no iPhone.
7. Faça um push (ou clique em "Start new build" no Codemagic). Em 10 a 20 minutos, o BlckCam aparece no TestFlight.

## Desenvolvimento num Mac (opcional)

```bash
brew install xcodegen
cd blckcam && xcodegen generate && open BlckCam.xcodeproj
```

O scan só funciona num iPhone de verdade, porque o simulador não tem LiDAR.
