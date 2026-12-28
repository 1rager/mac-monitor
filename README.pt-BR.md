# Mac Monitor

[English](README.md) · **Português**

Um monitor de recursos nativo para macOS. Veja CPU, memória, GPU, rede, disco, bateria e temperatura na barra de menus, na mesa e nos widgets da Apple, e escolha exatamente o que aparece e como.

![Blocos na mesa](images/blocks.png)

- **Barra de menus:** números e gráficos em tempo real, na ordem que você quiser.
- **Blocos na mesa:** painéis em tempo real sobre o papel de parede, alinhados à mesma grade dos widgets da Apple.
- **Widgets da Apple:** dois widgets para a mesa e a Central de Notificações, com até 24 horas de histórico.
- **Um clique para investigar:** o clique abre o Monitor de Atividade na aba certa.
- **Do seu jeito:** linha, barras, anel ou número; cores; 10 temas; transparência; quatro tamanhos prontos ou o tamanho que você arrastar.
- **Leve:** lê apenas o que está na tela. Com seis blocos e três itens na barra de menus, usou cerca de 0,05% da CPU total e 25 MB de memória num M3 Pro.
- **Privado:** não tem nenhum código de rede. Nada sai do seu Mac.
- **Seis idiomas:** português (Brasil), inglês, espanhol, francês, alemão e italiano.

## Requisitos

- Um Mac com Apple silicon (M1 ou mais novo), notebook ou de mesa
- macOS 26 ou mais novo
- [Xcode](https://apps.apple.com/app/xcode/id497799835), grátis na App Store. Só as Command Line Tools não bastam.
- Opcional: um certificado gratuito Apple Development, necessário apenas para os widgets da Apple

Não há um arquivo pronto para baixar: você monta o app no seu próprio Mac com um comando.

## Instalação

1. **Instale o Xcode** e abra-o uma vez, para aceitar a licença e concluir a preparação.

2. **Crie o certificado gratuito** (pule se não quiser os widgets da Apple):
   1. No Xcode, abra **Settings > Accounts** (o nome pode variar um pouco entre versões) e adicione sua Conta Apple. Não é preciso ter conta paga de desenvolvedor.
   2. Selecione sua equipe e escolha **Manage Certificates…**
   3. Clique em **+** e escolha **Apple Development**.

3. **Baixe e instale.** No Terminal:

   ```bash
   git clone https://github.com/1rager/mac-monitor.git
   cd mac-monitor
   scripts/install.sh
   ```

   O script testa, compila, assina e copia o app para `/Applications`, e depois o abre. Ele nunca pede senha de administrador. Se algo falhar, ele diz o motivo e deixa a versão instalada como estava.

   O macOS pode pedir para usar a chave do seu certificado: digite a senha do Mac e escolha **Sempre Permitir**.

Se você tiver mais de um certificado, escolha com `MACMONITOR_IDENTITY="<nome>" scripts/install.sh`.

**Atualizar:** rode `git pull` e depois `scripts/install.sh` de novo. Suas configurações ficam, e existe sempre uma única cópia do app.

## Como usar

O Mac Monitor vive na barra de menus e só mostra um ícone no Dock enquanto as configurações estão abertas.

| Para… | Faça assim |
|---|---|
| Abrir o Monitor de Atividade | Clique num item da barra de menus, num bloco ou num widget |
| Abrir as configurações | Clique com o botão direito no item da barra ou num bloco, ou abra o app de novo |
| Esconder ou mostrar os blocos | Botão direito, depois **Ocultar do desktop** / **Mostrar no desktop** |
| Mover e redimensionar blocos | Botão direito, depois **Editar desktop** |
| Abrir junto com o Mac | Configurações > **Geral** > **Abrir junto com o Mac** |

### Barra de menus

Em Configurações > **System tray**, use **Adicionar** para incluir uma métrica e arraste os cartões para mudar a ordem. Selecione um cartão para mudar gráfico, legenda, valor e cor.

![Configurações da barra de menus](images/tray.png)

### Blocos na mesa

Em Configurações > **Desktop**, escolha um bloco na lista para vê-lo em tamanho real e mudá-lo. **Editar desktop** permite arrastar e redimensionar os blocos na própria mesa. Cada tela guarda o seu layout.

![Opções de um bloco](images/desktop.png)

**Todos os blocos**, no topo da lista, reúne tema, transparência e tela.

![Temas e transparência](images/themes.png)

### Widgets da Apple

1. Clique com o botão direito na mesa e escolha **Editar Widgets…**
2. Procure **Mac Monitor** e arraste um widget para a mesa.
3. Clique com o botão direito no widget e escolha **Editar "Mac Monitor"** para definir métricas, gráfico, período e cor.

Quem decide quando os widgets se atualizam é o macOS, em geral a cada 15 a 60 minutos. O botão ↻ do widget atualiza na hora. Para números em tempo real, use os blocos. O app precisa estar aberto para os widgets receberem leituras novas.

### Métricas

| Grupo | Métricas |
|---|---|
| CPU | total, por núcleo, núcleos de performance, núcleos de eficiência |
| Memória | usada, pressão, swap, composição |
| GPU | uso, memória |
| Rede | download, upload, ambos |
| Disco | leitura, escrita, espaço livre |
| Bateria | carga, consumo de energia, saúde, tempo restante |
| Temperatura | chip (média), chip (máxima), bateria, SSD |

Métricas de peças que o seu Mac não tem, como a bateria num Mac mini, não são oferecidas.

## Bom saber

- **Testado em um único Mac:** um MacBook Pro com M3 Pro e macOS 27. Outros Macs com Apple silicon devem funcionar, mas não foram testados.
- **A temperatura usa uma interface que a Apple não documenta.** Os nomes dos sensores mudam de um chip para outro. Em alguns Macs ela pode vir incompleta ou mostrar `--`, e uma atualização do macOS pode quebrá-la. Nada mais depende dela.
- **M5 Pro e M5 Max:** os dois tipos de núcleo podem aparecer juntos como "núcleos de performance".
- **Sem notarização.** Você mesmo monta e assina o app. Uma cópia enviada para outro Mac pode ser bloqueada lá.
- **O app não roda isolado (sandbox),** porque lê contadores do sistema. Os widgets rodam.

## Privacidade e dados

O Mac Monitor não tem código de rede, contas nem estatísticas de uso. Ele só grava no seu Mac:

| O quê | Onde |
|---|---|
| Configurações | `~/Library/Application Support/MacMonitor/` |
| Posição da janela e última página | `~/Library/Preferences/local.macmonitor.plist` |
| Até 24 horas de leituras, só das métricas usadas por widgets | `~/Library/Group Containers/<sua equipe>.local.macmonitor/` |

Ele também diz ao Monitor de Atividade em que aba abrir, e roda o `system_profiler` da Apple se você quiser mostrar a saúde da bateria.

**Antes de compartilhar um arquivo de configurações exportado,** saiba que ele inclui os nomes e identificadores das telas que você já usou.

Se um arquivo de configurações estiver estragado, ou vier de uma versão mais nova, o app guarda uma cópia do original ao lado antes de gravar.

## Desinstalar

Desligue **Abrir junto com o Mac** em Configurações > Geral e remova os widgets da mesa. Depois:

```bash
scripts/uninstall.sh        # remove o app e mantém suas configurações
scripts/uninstall.sh --all  # remove também as configurações e leituras
```

O macOS cuida de uma última pasta, `~/Library/Containers/local.macmonitor.widgets`. Você pode apagá-la pelo Finder.

## Problemas

| Problema | O que fazer |
|---|---|
| "Xcode is not ready" | Abra o Xcode uma vez. Se só as Command Line Tools estiverem selecionadas, rode `sudo xcode-select -s /Applications/Xcode.app` |
| O item não aparece na barra de menus | A barra pode estar cheia, e o macOS esconde o que não cabe. Abra o app de novo para chegar às configurações e retire alguns itens |
| O Mac Monitor não está na galeria de widgets | Veja se o instalador disse "without the Apple widgets". Se disse, crie o certificado e instale de novo. Se não, encerre a sessão e entre outra vez |
| Um widget mostra números antigos | Veja se o app está aberto e clique em ↻ no widget |

Achou um erro ou tem uma ideia? [Abra uma issue](https://github.com/1rager/mac-monitor/issues) e informe o modelo do Mac e a versão do macOS. Para um problema de segurança, veja [SECURITY.md](SECURITY.md).

## Licença

Copyright © 2026 **OMNIZE**.

O código está disponível, mas este não é um software de código aberto. Pela [PolyForm Strict License 1.0.0](LICENSE.md) e pelas [permissões adicionais](ADDITIONAL-PERMISSIONS.md):

- **Você pode** usar o Mac Monitor de graça, em casa ou no trabalho, e ler, compilar e instalar.
- **Você não pode** modificar, redistribuir nem vender.

Por isso, contribuições de código não são aceitas. Relatos e ideias são muito bem-vindos.

Mac, macOS, Xcode e Monitor de Atividade são marcas da Apple Inc. Este projeto não tem ligação com a Apple.

---

Powered by **OMNIZE**
