# Como atualizar um workspace do Beacon 26.12.2 para uma versão posterior

Este guia se aplica **somente a workspaces que usam o Beacon 26.12.2 na raiz e mantêm os projetos em repositórios Git filhos**. A versão de destino precisa incluir a nova estrutura, com o framework dentro da pasta `beacon/`. Para uma instalação nova, consulte o [guia de instalação](setup.md).

Na versão 26.12.2, as pastas `agentic/` e `scripts/` ficam lado a lado com os projetos da equipe. Na nova estrutura, os arquivos do Beacon passam a ficar juntos. Os repositórios filhos continuam no mesmo lugar, com suas próprias branches e alterações locais.

Neste guia, vamos usar como exemplo uma equipe que trabalha em dois projetos, `api` e `frontend`. Ao longo dos dois primeiros passos, você terá três diretórios independentes.

```text
projetos/
├── workspace/               Ambiente de trabalho que será atualizado
│   ├── agentic/
│   ├── scripts/
│   ├── api/                 Repositório filho
│   └── frontend/            Repositório filho
├── workspace-backup/        Cópia de segurança criada no passo 1
└── beacon-atualizado/       Clone da nova versão criado no passo 2
```

**A atualização acontece em `workspace/`.** O backup fica reservado para recuperação. O clone fornece os arquivos da nova versão. Nenhum dos dois deve ficar dentro do workspace.

## Passo 1. Faça um backup completo e registre o estado do Git

Antes de começar, pause os agentes e feche as IDEs que possam alterar arquivos durante a cópia. Isso evita, por exemplo, que uma execução acrescente informações ao histórico de um ticket depois que ele já foi copiado.

Copie todo o diretório `workspace/` para `workspace-backup/`. Inclua os arquivos ocultos, as pastas `.git` da raiz e dos filhos, os tickets, a base de conhecimento, os logs e as configurações locais. Uma clonagem do repositório deixaria de fora os arquivos ignorados pelo Git e as alterações ainda sem commit.

Se a equipe usa Claude Code ou Antigravity, guarde também uma cópia dos plugins correspondentes em `~/.claude/plugins/` e `~/.gemini/config/plugins/`. Esses diretórios ficam na conta do usuário, fora do workspace, e podem ser atualizados durante a reinstalação.

### Registre o que estava em andamento

Na raiz do workspace original, se ela for versionada, execute os comandos abaixo. Depois, repita-os dentro de **cada repositório filho**. No nosso exemplo, isso significa entrar em `workspace/api/` e em `workspace/frontend/` e fazer a mesma conferência.

```bash
git rev-parse HEAD
git branch --show-current
git status --short --ignored
git ls-files -s
git remote -v
```

Salve os resultados em arquivos separados por repositório, em um local protegido fora do workspace. Eles serão a referência para as verificações do passo 9.

- A revisão e a branch identificam o ponto em que cada projeto estava.
- O status mostra as alterações locais e os arquivos ignorados.
- O índice, listado por `git ls-files -s`, registra as versões já preparadas para o próximo commit.
- Os remotos indicam de onde cada repositório recebe atualizações. Confira se os endereços contêm informações privadas antes de compartilhar o registro.

Se houver mudanças pendentes em arquivos que serão substituídos, combine com o responsável como preservá-las. Antes de prosseguir, abra a pasta de backup e confira se consegue localizar um ticket conhecido, os arquivos de configuração e uma alteração local que ainda não foi enviada ao Git.

## Passo 2. Clone a nova versão do Beacon fora do workspace

A partir da pasta que contém o workspace, faça um clone independente do repositório do Beacon. No exemplo, o terminal deve estar em `projetos/`. Substitua `TAG_DA_VERSAO` pela tag posterior à 26.12.2 que a equipe escolheu instalar.

```bash
git clone --branch TAG_DA_VERSAO --single-branch https://github.com/wtaiatella/beacon.git beacon-atualizado
git -C beacon-atualizado describe --tags --exact-match
```

O segundo comando deve exibir a tag escolhida. Confira também se o clone contém `beacon-atualizado/beacon/scripts/setup-agentic.sh` e `beacon-atualizado/beacon/scripts/migrate-data.py`. Se esses arquivos estiverem ausentes, confira a versão antes de modificar o workspace.

A diferença entre as duas pastas será importante no passo 4. **`beacon-atualizado/` é o repositório inteiro. A pasta que será copiada é `beacon-atualizado/beacon/`.** Assim, o histórico Git do clone fica separado do histórico do workspace.

## Passo 3. Proteja as instruções da equipe antes de reinstalar

> [!WARNING]
> **Confirme o backup de `AGENTS.md`, `CLAUDE.md` e `CONTRIBUTING.md` antes de continuar.**
> O instalador substitui integralmente os arquivos de instruções antigos sem marcadores e restaura a versão oficial de `CONTRIBUTING.md`. Se você personalizou esses arquivos, transfira as orientações da equipe para `WORKSPACE.md` antes do passo 7.

Compare os arquivos da raiz com as fontes do clone atualizado. A tabela mostra o que acontecerá durante a reinstalação.

| Arquivo no workspace | Fonte em `beacon-atualizado/` | Como será atualizado |
|---|---|---|
| `AGENTS.md` | `beacon/AGENTS.md` | Todas as IDEs recebem as instruções do Beacon. |
| `CLAUDE.md` | `beacon/adapters/claude/CLAUDE.md` | A instalação de `claude` ou `all` atualiza este arquivo. O upgrade também atualiza um arquivo existente. |
| `CONTRIBUTING.md` | `beacon/CONTRIBUTING.md` | A instalação e o upgrade substituem o documento inteiro pela versão oficial. |

Se você encontrar um comando próprio para executar os testes da API, por exemplo, copie essa orientação para o `WORKSPACE.md` do projeto. Para distinguir alterações da equipe de instruções antigas do Beacon, consulte no backup `agentic/AGENTS.md` e `agentic/adapters/claude/CLAUDE.md`. Preserve as convenções do projeto e as informações sobre o rastreador e os anexos. O passo 8 ajudará a organizá-las.

### Como os marcadores funcionam

Quando não encontra nenhum marcador em `AGENTS.md` ou `CLAUDE.md`, o instalador grava o documento oficial inteiro. Você pode deixar o arquivo antigo na raiz depois de conferir o backup. Se preferir retirá-lo, o instalador criará o arquivo correspondente à IDE escolhida.

Quando encontra um par válido, o instalador atualiza apenas o conteúdo entre os comentários abaixo. Caso precise manter alguma orientação diretamente no arquivo, recupere-a do backup depois da instalação e coloque-a fora do bloco.

```html
<!-- beacon:begin -->
Conteúdo gerado pelo instalador do Beacon.
<!-- beacon:end -->

Orientação adicional da equipe que deve permanecer nas próximas atualizações.
```

Se faltar um dos marcadores, se aparecerem em ordem inversa ou se houver mais de um par, a atualização dos documentos será interrompida. Compare o arquivo com o backup e deixe apenas um par válido.

### Se uma instalação anterior já duplicou o texto

Abra o arquivo e procure o primeiro marcador de início. Se houver um manual antigo inteiro acima dele, uma nova instalação preservará esse texto porque ele está fora do bloco gerenciado. Depois de guardar uma cópia, transfira as personalizações para `WORKSPACE.md` e retire apenas a cópia antiga do manual. Mantenha o bloco delimitado e as orientações próprias que ainda deseja conservar. Repita o passo 7 e confira o resultado.

O instalador também guarda os arquivos que vai modificar em uma pasta exclusiva dentro de `.beacon/backups/`. O terminal informa o caminho da cópia. Esse backup adicional cobre os documentos alterados, enquanto o backup do passo 1 permite recuperar o workspace completo.

## Passo 4. Copie o framework, revise os modelos e remova as pastas antigas

Copie a pasta `beacon/` que está dentro do clone para a raiz do workspace. Se você ainda está em `projetos/` e **não existe uma pasta `workspace/beacon/`**, pode fazer a cópia com o comando abaixo.

```bash
cp -R beacon-atualizado/beacon workspace/
```

Se `workspace/beacon/` já existir, descubra primeiro o que ela contém. Pode ser uma tentativa anterior de atualização ou até um projeto da equipe com o mesmo nome. Compare o conteúdo e resolva essa situação antes de copiar os arquivos.

Ao terminar, confira se o instalador está em `workspace/beacon/scripts/setup-agentic.sh`. Os projetos `workspace/api/` e `workspace/frontend/` devem continuar nos mesmos caminhos.

### Revise os modelos antes de apagar a estrutura antiga

Compare os arquivos de `workspace/agentic/models/` com os de `workspace/beacon/models/`. Se a equipe configurou modelos específicos para alguma IDE, use o novo `example.yml` como referência para transferir as escolhas que ainda se aplicam. Preserve o exemplo distribuído com a nova versão.

Confira também se alguém acrescentou agentes, comandos ou scripts próprios às pastas antigas. Transfira essas personalizações para um local mantido pela equipe, fora de `beacon/`, e atualize as referências que ainda apontam para os caminhos anteriores.

**Depois de conferir a cópia, os modelos e as personalizações, apague `workspace/agentic/` e `workspace/scripts/`.** A pasta `workspace/beacon/scripts/` faz parte da nova instalação e deve permanecer. Mantenha por enquanto `knowledge/`, `docs/local/` e os arquivos de histórico, que serão usados no passo 6.

## Passo 5. Confira o que o Git já acompanha

O novo `.gitignore` do Beacon contém regras para os caminhos que acabaram de mudar. O arquivo antigo do workspace pode conter regras que só fazem sentido para a sua equipe, como os nomes dos repositórios filhos e diretórios de ferramentas locais.

Compare `workspace/.gitignore` com `beacon-atualizado/.gitignore`. Mantenha o arquivo do projeto e confira as entradas específicas da equipe. No exemplo deste guia, as regras `/api/` e `/frontend/` evitam que a raiz inclua os repositórios filhos no próprio histórico.

No passo 7, o instalador acrescentará as regras ausentes de `beacon/templates/gitignore`, incluindo `/docs/specs/` e `/.beacon/`. Revise também as exceções locais, especialmente as linhas iniciadas por `!`, pois elas podem mudar o resultado das regras. A conferência do passo 9 mostra como testar os caminhos.

Revise os links do `README.md` da equipe que apontavam para `agentic/` ou `scripts/`. Por exemplo, o fluxo de execução agora fica em `beacon/skills/run-pipeline/SKILL.md`. O instalador deixa o README do projeto intacto.

**Daqui em diante, execute os comandos na raiz do workspace de trabalho.** Se o terminal ainda estiver em `projetos/`, entre na pasta com `cd workspace`.

Se a raiz for versionada, confira quais tickets e arquivos de consumo já estão no índice.

```bash
git ls-files docs/specs docs/usage-events.tsv
```

Os arquivos que aparecerem nessa lista continuarão versionados. O `.gitignore` impede que novos tickets entrem no Git por engano, mas preserva o que já era acompanhado. Se a equipe quiser retirar algum arquivo antigo do índice, trate essa decisão separadamente da atualização.

## Passo 6. Transfira o conhecimento e o histórico local

O Beacon agora guarda o conhecimento compartilhado em `docs/knowledge/` e os registros individuais em `.beacon/`. O ponto no início do nome distingue essa pasta de `beacon/`, onde está o código do framework.

O utilitário de migração copia os dados e mantém os originais disponíveis para conferência. Os tickets continuam em `docs/specs/`, inclusive os que já têm uma execução em andamento.

| Origem | Destino | Conteúdo |
|---|---|---|
| `knowledge/` | `docs/knowledge/` | Conhecimento de cada projeto e fluxos em `global-kb/` |
| `docs/local/` | `.beacon/local/` | Cache e registros locais das IDEs |
| `docs/audit.log` | `.beacon/audit.log` | Histórico de eventos das sessões |
| `docs/usage-events.tsv` | `.beacon/usage-events.tsv` | Eventos de consumo e contagens de tokens |

Comece com uma prévia. Sem argumentos, o comando lista os arquivos pendentes sem gravar nada.

```bash
python3 beacon/scripts/migrate-data.py
```

Se a origem e o destino já tiverem um arquivo idêntico, o utilitário pula essa cópia. Se encontrar conteúdo divergente ou um link simbólico no caminho, ele interrompe a operação antes da primeira gravação.

Por exemplo, se houver duas versões de `api/_index.md`, compare-as com a equipe. Uma delas pode conter informações sobre a arquitetura que a outra ainda não recebeu. Preserve as duas versões no backup, concilie o conteúdo e deixe a versão acordada nos dois caminhos antes de repetir a prévia. Se o problema for um link simbólico, descubra primeiro onde estão os dados reais e quem mais usa aquele destino.

Quando a lista corresponder ao que você espera transferir, aplique a cópia e repita a prévia.

```bash
python3 beacon/scripts/migrate-data.py --apply
python3 beacon/scripts/migrate-data.py
```

O resultado esperado da última consulta é **`0 files pending`**. Se esse resultado apareceu já na primeira consulta e você esperava encontrar dados, confirme se está no workspace correto e se as pastas de origem ainda estão disponíveis.

## Passo 7. Reinstale o Beacon nas IDEs que a equipe usa

A reinstalação faz com que cada IDE passe a usar os agentes, comandos e configurações da nova versão. Escolha a opção correspondente ao ambiente que você quer atualizar.

| Ambiente | Opção do instalador |
|---|---|
| Cursor | `cursor` |
| Claude Code | `claude` |
| Antigravity | `antigravity` |
| As três IDEs | `all` |

O exemplo usa o Cursor. Se você escolheu outra opção, substitua `cursor` nos dois comandos. Primeiro, confira as ações previstas pelo instalador.

```bash
bash beacon/scripts/setup-agentic.sh cursor --dry-run
```

Se aparecer um conflito com um arquivo existente, compare-o com o backup. Os arquivos `.agentic-managed` registram quais caminhos eram administrados pelo Beacon. Preserve esses registros para que o instalador consiga distinguir os arquivos gerados das extensões da equipe.

Quando os caminhos estiverem corretos, execute a instalação.

```bash
bash beacon/scripts/setup-agentic.sh cursor
```

Confira os arquivos gerados na raiz. Se no passo 3 você separou algum trecho para manter diretamente em `AGENTS.md` ou `CLAUDE.md`, copie-o agora para fora do bloco do Beacon. Em seguida, repita o comando de instalação e confirme que as orientações continuam presentes e que o bloco gerado aparece apenas uma vez.

O [guia de instalação](setup.md) descreve os componentes de cada IDE. Os guias específicos ficam em `beacon/adapters/<ide>/docs/`, e os guias compartilhados ficam em `beacon/docs/`.

## Passo 8. Atualize o WORKSPACE.md com a ajuda da IA

O instalador preserva o `WORKSPACE.md` porque é nele que a equipe descreve como o projeto funciona. A nova versão distribui uma referência em `beacon/templates/WORKSPACE.md`. Use essa referência para identificar o que falta no documento atual sem perder informações próprias do projeto.

Abra o workspace de trabalho na IDE e inicie uma conversa com a IA na raiz que contém `WORKSPACE.md` e a pasta `beacon/`. Copie e cole o pedido abaixo. Se a equipe usa uma integração específica, tenha à mão a documentação que explica como ela retorna os tickets e seus anexos.

```text
Atualizei o Beacon e preciso adaptar o WORKSPACE.md deste workspace.
Leia o arquivo atual e compare-o com beacon/templates/WORKSPACE.md,
beacon/AGENTS.md, beacon/agents/mcp-issues.md e, se existir,
docs/workspace-tools.md. Confira os caminhos na árvore do projeto.

Altere exclusivamente o WORKSPACE.md da raiz. Preserve o idioma,
a arquitetura, as regras de negócio, os ambientes, as convenções e
as orientações da equipe. Atualize caminhos e links antigos do Beacon
conforme os destinos que você conseguir verificar.

Aproveite a seção existente sobre o rastreador, se houver. Evite
duplicar conteúdo e mantenha estes títulos exatamente como escritos:

### Content format
Descreva como o rastreador fornece o conteúdo dos tickets e comentários.
Inclua o parâmetro de formato somente se estiver documentado.

### Attachment download
Explique como a equipe obtém os anexos.

#### Method
Registre o comando aprovado em um bloco de código apenas se conseguir
confirmá-lo. Mencione somente os nomes das variáveis de ambiente.
Nunca copie valores de credenciais nem execute comandos de download.

Se a equipe não usa uma integração, mantenha os títulos e registre
que ela não está configurada. Se faltarem informações ou houver
instruções contraditórias, pergunte antes de preencher esses pontos.
Não transforme comandos de exemplo em configurações ativas.

Ao terminar, resuma as mudanças, os links corrigidos e as pendências.
```

Leia as alterações antes de aceitá-las. Confira principalmente se as regras de negócio continuam completas e se o método de download corresponde ao que a equipe usa. Um exemplo de configuração pode servir de referência, mas o agente de tickets pode executar um comando colocado sob `Method`.

## Passo 9. Verifique a atualização e teste a retomada do trabalho

Execute as duas verificações abaixo a partir da raiz do workspace.

```bash
bash beacon/tests/test-layout.sh
bash beacon/tests/test-knowledge.sh
```

O primeiro teste verifica os arquivos distribuídos pelo Beacon e a seleção dos repositórios filhos. O segundo verifica a descoberta do conhecimento e a estrutura do contrato do projeto. Se faltar uma seção obrigatória, volte ao passo 8. Um aviso sobre `Method` indica que o teste não encontrou um método de download declarado. O teste não acessa o rastreador nem confirma que as credenciais funcionam.

Antes de liberar o workspace para a equipe, escolha um ticket que você conhece e confira se consegue voltar ao ponto em que parou. As verificações abaixo ajudam a identificar o que mudou durante a atualização.

### Compare o estado do Git com o registro do passo 1

Repita os comandos do primeiro passo na raiz versionada e em cada repositório filho. Na raiz, você deve reconhecer a substituição de `agentic/` e `scripts/` por `beacon/`, além das mudanças que fez na documentação e no `.gitignore`. Nos filhos, confira se a revisão, a branch, as alterações locais e os arquivos preparados para commit continuam como antes.

Na raiz versionada, o comando abaixo deve imprimir os dois caminhos de exemplo. Isso confirma que o Git ignora tanto o anexo de um ticket novo quanto o log local.

```bash
git check-ignore docs/specs/novo/attachments/exemplo .beacon/audit.log
```

### Confira um ticket em andamento

Escolha um ticket com histórico e substitua `2026-12-18-exemplo` pelo nome da pasta correspondente.

```bash
bash beacon/scripts/tools/session-memory.sh --ticket docs/specs/2026-12-18-exemplo read
```

Compare a última decisão exibida com o conteúdo do backup. A retomada depende de `_run/timeline.md`, que deve permanecer junto ao ticket. Se houve investigação prévia, confira também os relatórios `pre-plan/specialists/repo-sync.md` e `pre-plan/specialists/related-work.md` e o resumo em `pre-plan/merged-brief.md`.

Se existir um arquivo `_run/attach-target.txt`, confirme se ele aponta para o repositório filho correto. No nosso exemplo, um ticket da API deve apontar para `workspace/api/`. Se o caminho estiver desatualizado, refaça a seleção com o comando abaixo.

```bash
bash beacon/scripts/tools/attach-project.sh --ticket docs/specs/2026-12-18-exemplo --no-cursor
```

O seletor procura repositórios Git diretamente abaixo da raiz. A opção `--no-cursor` permite revisar a seleção sem abrir a IDE. Se o projeto esperado não aparecer, confira sua localização antes de escolher outro.

### Valide o conhecimento e o histórico de consumo

Abra o arquivo `docs/knowledge/api/_index.md` do projeto de exemplo ou o equivalente da sua equipe. Siga uma referência até o documento correspondente e, se a equipe usa a base global, confira uma dependência em `docs/knowledge/global-kb/`.

Se havia um histórico de consumo, compare o arquivo antigo com a cópia antes de iniciar novas execuções que registrem consumo.

```bash
cmp docs/usage-events.tsv .beacon/usage-events.tsv
```

Quando os arquivos são idênticos, `cmp` termina sem imprimir nada. Você também pode conferir os totais de uma sessão conhecida. No exemplo abaixo, substitua `sessao-123` pelo valor da coluna `session_id` e informe o cenário e o projeto correspondentes.

```bash
bash beacon/scripts/tools/metrics.sh export sessao-123 revisao-de-ticket api
```

O identificador da sessão seleciona os eventos. O cenário e o projeto são informados por você porque o histórico antigo não guarda esses dados. Compare o número de eventos e os totais de tokens com os registros originais. Um total `null` indica que faltou alguma medição.

### Abra as IDEs e conclua a migração

Abra o workspace nas IDEs utilizadas pela equipe. Confira se os comandos do Beacon estão disponíveis, se as extensões próprias continuam funcionando e se as instruções do projeto aparecem uma única vez.

Depois da conferência, arquive as cópias antigas dos dados e dos guias que foram substituídos. Revise especialmente `docs/reference/` e `docs/adapters/`, onde pode haver documentos acrescentados pela equipe. Preserve os arquivos já versionados e mantenha o backup até que a equipe confirme que retomou o trabalho.

### Se alguma verificação falhar

Se a transferência de dados foi interrompida, volte à prévia do passo 6. O utilitário reconhece os arquivos idênticos e mostra o que ainda falta copiar. Se o problema estiver na instalação de uma IDE, guarde a mensagem de erro, confira o caminho apontado e repita o passo 7 com a mesma versão.

Se um ticket perdeu histórico ou um repositório mudou de forma inesperada, pause as gravações e guarde o estado atual separadamente. Ele pode conter trabalho posterior ao backup. Restaure a cópia do passo 1, incluindo o índice do Git e os plugins afetados. Use os registros de cada repositório para conferir a restauração antes de recuperar, com os responsáveis, as alterações feitas depois do backup.

## Atualizações depois da migração manual

Se você copiou a pasta `beacon/` no passo 4, é normal que o Git do projeto a mostre como uma pasta nova. O atualizador identifica a versão instalada comparando os arquivos com o histórico de `upstream`. A atualização mantém o índice do projeto intacto. Você não precisa adicionar o framework ao Git do projeto.

Se o atualizador instalado ainda recusa a cópia manual, use o script de um clone atualizado do Beacon fora do workspace. Execute os comandos abaixo na raiz do workspace consumidor. O exemplo usa o clone do passo 2 e a branch de validação da migração.

```bash
bash ../beacon-atualizado/beacon/scripts/upgrade.sh --workspace "$PWD" feat/consolidacao-estrutural
```

Confira a revisão identificada e os arquivos que vão mudar. Se houver alteração local, arquivo desconhecido ou histórico insuficiente para identificar a cópia, o script interrompe a operação. Compare os caminhos indicados com o backup antes de tentar novamente. Evite copiar apenas o script novo sobre a instalação antiga, pois isso altera o conteúdo usado na comparação.

Se você já copiou `upgrade.sh` e `upgrade-manual.py` sobre a instalação antiga, mantenha os arquivos no lugar e execute a prévia **pelo clone externo**. A mensagem `Verified copied updater pair` indica que o atualizador reconheceu o par de scripts e confirmou a revisão dos demais arquivos. Na aplicação, os dois scripts copiados ficam no backup e a pasta ativa recebe os arquivos da revisão publicada. Se a prévia ainda indicar divergências, não apague os arquivos apontados. Compare-os com o backup antes de continuar.

Quando a prévia estiver correta, aplique e confira a atualização.

```bash
bash ../beacon-atualizado/beacon/scripts/upgrade.sh --workspace "$PWD" --apply feat/consolidacao-estrutural
bash ../beacon-atualizado/beacon/scripts/upgrade.sh --workspace "$PWD" --check feat/consolidacao-estrutural
```

Antes de trocar a pasta, o atualizador guarda a versão anterior em `.beacon/backups/upgrade-*/beacon/`. As configurações locais de modelos acompanham a nova instalação. Se encontrar `usage-events.tsv`, `audit.log` ou `local/.model-snapshot` dentro de `beacon/`, ele os transfere para os caminhos correspondentes em `.beacon/` quando o destino está livre. Se houver versões diferentes, ele preserva a versão ativa e indica onde encontrar a outra no backup para comparação.

Quando a revisão instalada já incluir o novo atualizador, você poderá voltar a usar `./beacon/scripts/upgrade.sh` diretamente, sem `--workspace`. Informe a branch em cada comando enquanto a mudança estiver em validação. Sem o nome da branch, o script consulta a `main`.
