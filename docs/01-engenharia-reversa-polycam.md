# Engenharia reversa funcional do Polycam e a especificação do app próprio

> Fonte: gravação de tela do iPhone feita pelo Michael em 04/12/2026 (33 s), com a home, o visualizador de uma planta e os tutoriais de planta e de passeio virtual.
> O método é **funcional**: descreve o que o app faz e como, observando o uso. Não usa código, marca, textos nem imagens do Polycam. O app novo é escrito do zero.

---

## 1. O que o Polycam mostra no vídeo

### 1.1 Home / biblioteca
- **Topo:** conta do usuário, botão "Atualizar aplicativo", notificações e **+** (nova captura).
- **Busca**, mais filtro, alternância de visualização (grade/lista) e menu "…".
- **Card "O que você quer criar?"**, com 5 atalhos:
  | Atalho | O que faz |
  |---|---|
  | Planta | escaneia e gera planta baixa 2D |
  | Passeio virtual | navega pelo ambiente usando as fotos tiradas durante o scan |
  | Arquivo 3D | importa um modelo 3D pronto |
  | Ambiente 3D | escaneia um cômodo/espaço inteiro em 3D |
  | Objeto 3D | escaneia um objeto (ex.: o tênis da biblioteca) |
- **Biblioteca** em grade, com miniatura 3D e um selo de tipo (**Fp** = floorplan, **Ob** = objeto), data, menu "…" e ícone de nuvem (enviar para a nuvem).
- **Vídeos de ajuda** (ex.: "LiDAR vs. Photo Mode").
- **Botão flutuante de câmera**, para capturar rápido.
- **Abas inferiores:** Biblioteca · Explorar (comunidade pública) · Equipe/Compartilhados · Perfil.

### 1.2 Modos de captura (seletor na câmera)
`FLOORPLAN` · `SPACE` · `OBJECT` · `360` · `UPLOAD`

Durante a captura aparecem instruções na tela ("Aponte a câmera para a borda superior da parede"), com botões de pausa e de concluir.

### 1.3 Visualizador de um ambiente escaneado
- **Topo:** voltar, menu, "Carregar" (sincronizar/upload), compartilhar e baixar/exportar.
- **Alternância 3D ↔ planta 2D** e o botão **Camadas** (mostrar/ocultar móveis, paredes, cotas…).
- **Barra lateral:** modo passeio (bonequinho), vista de cima (planta), vista 3D/caixa, captura de imagem e marcadores.
- **Barra inferior:** **Medir** · **Planta** · **Reports** (relatórios de áreas e medidas) · **Vistas** (câmeras salvas) · **Comentários** · mais.
- O modelo do ambiente é **paramétrico e "limpo"**: paredes brancas, portas, janelas e móveis em blocos simplificados. É o resultado típico do RoomPlan da Apple.

### 1.4 Fluxos dos tutoriais
- **Planta:** capturar em modo Space/Floorplan → ver e baixar a planta → editar a planta.
- **Passeio virtual:** capturar em modo Space → abrir o passeio (linha do tempo "Frame 17 of 195", com voltar e avançar) → sincronizar com a web para ver em outros aparelhos.

---

## 2. Tecnologia por trás (o que o iPhone 16 Pro Max oferece)

| Recurso do app | Framework Apple | Observação |
|---|---|---|
| Escanear cômodo (paredes, portas, janelas, móveis) | **RoomPlan** (usa o LiDAR) | Gera um modelo paramétrico: cada parede é uma superfície separada, ótimo para trocar a cor de cada uma. Une vários cômodos numa casa (`StructureBuilder`). |
| Planta baixa 2D com medidas | RoomPlan + desenho próprio (SwiftUI/Canvas) | Projeta as paredes vistas de cima. Exporta em PDF/PNG (e depois DXF para CAD). |
| Trocar cor/material de parede, piso e móveis | **RealityKit** (ou SceneKit) | Toca na parede → escolhe a cor ou textura. Fase 2: textura fotográfica real do ambiente. |
| Escanear objeto em 3D | **Object Capture** (`ObjectCaptureSession` + `PhotogrammetrySession`, no próprio aparelho) | Gera USDZ. |
| Exportar para impressora 3D | **ModelIO** (USDZ → OBJ/STL) | Para imprimir, a malha precisa ser fechada ("watertight"). Escala real em mm. |
| Inserir o objeto escaneado na casa | RealityKit | Ex.: escaneia o sofá e o posiciona no modelo do cômodo. |
| Ver em realidade aumentada | ARKit / AR Quick Look | Coloca o modelo em escala real no ambiente. |
| Medir | RoomPlan (dimensões) + ARKit raycast | |
| Passeio virtual | Fotos (frames) gravados durante o scan + linha do tempo | Fica para uma fase posterior. |

**Conclusão técnica:** o app **precisa ser nativo iOS (Swift + SwiftUI)**. Escanear com LiDAR não funciona em app web.

---

## 3. Especificação do app próprio (nome a definir)

### Princípios
- Idioma: pt-BR.
- Foco inicial: **casa**, ou seja, escanear, gerar planta e testar novos visuais.
- Fase 1 roda 100% no aparelho (sem servidor nem conta), com dados salvos localmente (SwiftData + arquivos).
- O que fica de fora por enquanto, por não servir ao objetivo: comunidade/Explorar, equipes, comentários, upload para a nuvem e modo 360.

### Fase 1: MVP da casa
1. **Home/biblioteca:** cards "Escanear cômodo", "Escanear casa (vários cômodos)" e "Escanear objeto", mais a grade de projetos com selo de tipo.
2. **Captura de cômodo** com RoomPlan, com instruções na tela e a opção de adicionar mais cômodos ao mesmo projeto.
3. **Visualizador 3D:** girar, zoom e alternância 3D ↔ planta 2D.
4. **Planta 2D:** paredes com cotas, portas, janelas, área de cada cômodo e área total. Exporta em PDF/PNG.
5. **Editor de visual:** tocar numa parede, piso ou móvel → paleta de cores (+ código hex) → aplicar. Comparar antes/depois e salvar variações ("Sala – opção cinza", "Sala – opção verde").
6. **Medir:** distâncias e alturas no modelo.
7. **Exportar/compartilhar:** USDZ (abre no AR Quick Look), OBJ e imagem.

### Fase 2: objetos e impressão 3D
8. **Captura de objeto** com Object Capture, gerando o modelo texturizado.
9. **Biblioteca de objetos** para inserir no modelo da casa (substituir o bloco "sofá" do RoomPlan pelo sofá escaneado).
10. **Exportar STL/OBJ** para impressão, com escala em mm e um aviso quando a malha não for fechada.

### Fase 3: evoluções
- Texturas fotográficas das paredes reais e troca de cor "realista".
- Visualização em RA (pintar a parede vendo pela câmera).
- Passeio virtual, exportação DXF para AutoCAD/SketchUp, catálogo de móveis e materiais, e sincronização na nuvem.

---

## 4. Pré-requisitos para desenvolver

- **Mac com Xcode** (obrigatório para compilar e instalar no iPhone). O Claude Code escreve o código, mas compilar exige o Mac. Dá para usar o Claude Code direto no Mac ou conectar o Mac a esta sessão via Remote Control.
- **Conta Apple:** a gratuita já instala no seu próprio iPhone (precisa reinstalar a cada 7 dias). A paga (US$ 99/ano) é necessária para TestFlight e App Store.
- **iPhone 16 Pro Max:** tem LiDAR e suporta RoomPlan e Object Capture.
