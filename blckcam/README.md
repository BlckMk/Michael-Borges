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

O código é compilado num Mac na nuvem pelo **GitHub Actions** (`.github/workflows/blckcam-build.yml`). A cada push, ele confere se o app compila e gera o arquivo **`BlckCam.ipa`**, sem assinatura.

### Caminho gratuito: Apple ID comum + Sideloadly (precisa de um PC com Windows)

Limites de uma conta Apple gratuita:
- O app **expira em 7 dias**. Basta reinstalar (seus projetos e scans **continuam salvos**, desde que você não apague o app).
- No máximo 3 apps instalados assim ao mesmo tempo.

**Uma vez só:**
1. No PC com Windows, instale o **iTunes** (versão do site da Apple, não a da Microsoft Store) e o **Sideloadly** (sideloadly.io).
2. No iPhone, ative **Ajustes → Privacidade e Segurança → Modo de Desenvolvedor**. O iPhone reinicia. Se a opção não aparecer, ela surge depois da primeira instalação.

**A cada versão nova (ou a cada 7 dias):**
1. No GitHub, abra o repositório → aba **Actions** → a última execução com ✅ de "BlckCam · compilação". Em **Artifacts**, baixe **BlckCam-ipa-N** e descompacte: dentro está o `BlckCam.ipa`.
2. Ligue o iPhone no PC pelo cabo e toque em "Confiar" se ele pedir.
3. No Sideloadly, arraste o `BlckCam.ipa`, informe seu Apple ID e clique em **Start**. Na primeira vez, ele pode pedir o código de verificação de dois fatores.
4. No iPhone: **Ajustes → Geral → VPN e Gerenciamento de Dispositivos** → seu Apple ID → **Confiar**.
5. Abra o BlckCam.

> Dica: o Sideloadly tem a opção de renovar automaticamente pelo Wi-Fi, desde que o PC esteja ligado na mesma rede.

### Caminho pago (futuro): TestFlight, sem PC e sem expirar

Com o Apple Developer Program (US$ 99/ano), o `codemagic.yaml` compila, assina e envia ao **TestFlight**, e a instalação é direto no iPhone. Ele não roda enquanto não for configurado no Codemagic.

<details>
<summary>Passo a passo do caminho pago</summary>

1. **Apple Developer Program:** inscreva-se em developer.apple.com/programs.
2. **Identificador do app:** em developer.apple.com → Identifiers → **+** → App IDs → App, com o Bundle ID `com.blckmk.blckcam`.
3. **App Store Connect:** Apps → **+** → Novo app (iOS, nome "BlckCam" ou outro, se já existir), com o Bundle ID acima e qualquer SKU.
4. **Chave de API:** Usuários e Acesso → Integrações → App Store Connect API → **+** (App Manager). Baixe o `.p8` e anote o Issuer ID e o Key ID.
5. **Codemagic:** entre com o GitHub e adicione o repositório. Em Team settings → Integrations → Developer Portal, crie a chave com o nome **`BlckCam ASC`**. Em Code signing identities, gere um certificado *Apple Distribution*.
6. **TestFlight:** crie um grupo de teste interno com o seu e-mail e instale o app TestFlight no iPhone.

</details>

## Desenvolvimento num Mac (opcional)

```bash
brew install xcodegen
cd blckcam && xcodegen generate && open BlckCam.xcodeproj
```

O scan só funciona num iPhone de verdade, porque o simulador não tem LiDAR.
