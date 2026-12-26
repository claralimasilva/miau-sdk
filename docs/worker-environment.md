# Ambientes dos workers: verificar antes de implementar

Execute o preflight **antes** de formatar, resolver dependências, compilar, subir
um emulador ou disparar CI. Ele inspeciona somente o ambiente já preparado.
Se faltar algo, pare e informe Clara/Nana; não instale, baixe, reconfigure nem
tente novamente por conta própria. Escolha apenas o perfil necessário à tarefa.

## Uso

No Linux, com checkout pinado do SDK e do projeto consumidor:

~~~sh
python3 -B /caminho/miau-sdk/scripts/worker_preflight.py \
  --repo miaugic --directory /caminho/miaugic --mode quality
~~~

Modos:

- **quality**: Git, Python e toolchain do repositório; para Miau Decks, Node,
  npm, lockfile e linkedom. Não exige emulador ou navegador.
- **android-build**: acrescenta JDK, SDK, plataforma e Build Tools; para
  consumidores Flutter, confere NDK. Não inicia adb nem emulador.
- **emulator**: além do build, confere platform-tools, executável do emulador,
  imagem x86_64 instalada, acesso a KVM e nó de renderização GPU. Não cria AVD,
  não inicia guest e não mede renderer. Se não houver GPU host acessível, pare.
- **browser**: Miauboxd (Python 3.12, Node/npm, Playwright 1.58.2, Chromium
  headless shell) ou Miau Decks extensão (Node 22, lockfile da extensão,
  Playwright/core 1.66.1, Chromium completo). Exige ELF x86_64 da revisão
  declarada no pacote, não abre navegador e não aceita um mero shim.

Android: forneça a versão de Build Tools que o AGP/workflow seleciona, depois
de verificar a documentação/configuração do checkout exato. O API da imagem
não é o compileSdk. O script tenta ler os defaults do Flutter já instalado
(FlutterExtension.kt); quando não encontrados, exige valores conferidos por
você, via --compile-api e --ndk. Não adivinhe e não instale para descobrir.
O API de imagem padrão só existe para projetos com fixture CI inspecionada;
os demais exigem --image-api.

~~~sh
# Exemplos: substitua os placeholders pelos valores realmente revisados.
python3 -B /caminho/miau-sdk/scripts/worker_preflight.py \
  --repo miauyomi --directory /caminho/miauyomi --mode emulator \
  --build-tools '<versao-revisada>'

python3 -B /caminho/miau-sdk/scripts/worker_preflight.py \
  --repo miauboxd --directory /caminho/Miauboxd --mode browser \
  --node-modules /caminho/miau-browser/node_modules --json

# Miau Decks Chrome/Brave: o checkout deve conter extension/package-lock.json.
python3 -B /caminho/miau-sdk/scripts/worker_preflight.py \
  --repo miau-decks --directory /caminho/miau-decks --mode browser --json
~~~

O cache do Chromium é o caminho específico de PLAYWRIGHT_BROWSERS_PATH (ou
~/.cache/ms-playwright); também é possível informar --browser-cache.
O diretório do módulo não precisa estar dentro do repo: use o mesmo
NODE_PATH/prefixo isolado do workflow. Para Decks extensão, o padrão é
extension/node_modules e o teste usa launchPersistentContext(channel="chromium"),
por isso Chromium completo é obrigatório, não só headless shell. O perfil
quality do Decks continua separado, com linkedom e lockfile da raiz. Não procura o computador inteiro.

## Pins revisados

Fotografia das branches main consultadas em 26/12/2026, não uma promessa sobre
outras branches ou releases. Confirme o workflow do HEAD que vai testar; se
o pin mudou, atualize e revise o perfil antes de usar. O SDK não muda o
compilador do consumidor automaticamente.

| Repo | Flutter / mínimo Dart bundlado | JDK Android | Imagem CI | Evidência (HEAD + caminho) |
| --- | --- | --- | --- | --- |
| miau-sdk | 3.50.3 / >=3.14.3 <4.0.0 | — | — | 0a89d59, Flutter quality e kit-contract |
| Miauboxd | 3.50.3 / >=3.14.3 <4.0.0 | 21 | 34/google_apis/x86_64 | 1796b80, quality-checks.yml e screenshots.yml |
| miaugic | 3.50.3 / >=3.14.3 <4.0.0 | 21 | — | 982fe7e, quality.yml; pubspec exige Dart >=3.14.3 |
| miau-treino | 3.50.3 / >=3.14.3 <4.0.0 | 21 | 34/google_apis/x86_64 | 799325c, quality-checks.yml e android-startup-smoke.yml (NDK 28.2.13676358) |
| miau-remedios | 3.50.3 / >=3.14.3 <4.0.0 | 17 | — | 693cc60, quality-checks.yml |
| miau-croche | 3.50.3 / >=3.14.3 <4.0.0 | 21 | — | 3980910, quality-checks.yml |
| miauyomi | Kotlin/Gradle wrapper | 21 | 35/google_apis/x86_64 | a6b7681, .github/.java-version, build_pull_request.yml, miauyomi-account-android.yml; AndroidConfig.COMPILE_SDK = 36 |
| miau-decks | Node 22, npm instalado, lockfile v3/linkedom 0.18.12 | — | — | 19ff65a, release.yml, package.json, package-lock.json |
| Decks extensão (PR #4) | Node 22, Playwright/core 1.66.1 | — | Chromium completo | e5d26e4, chromium.yml, extension/package-lock.json e extension/test.cjs |

O Flutter é conferido pelos metadados existentes, com pin exato 3.50.3, e o
Dart do PATH deve vir do mesmo SDK. Não chamamos flutter --version (que pode
preparar cache). Exigimos Dart bundlado estável >=3.14.3 <4.0.0 como piso
compatível com o pubspec revisado do Miaugic; não afirmamos uma versão exata
do Dart distribuído pelo Flutter sem metadados oficiais de release. Um SDK
3.50.1 / Dart 3.14.0 não satisfaz esse preflight.
O JDK 21 usado para executar Gradle no Miauyomi não altera o target JVM 17
do código. O lockfile do Decks é inspecionado para a versão relevante; a
verificação integral da resolução continua no npm ci/build:check do projeto.
O workflow do SDK fixa Dart **3.14.3 exato** no job do pacote Dart puro
miau_core; essa é uma seleção independente do Flutter. O preflight padrão
confere o Dart bundlado e não substitui esse job.

O smoke web Boxd está em Ubuntu 24.04 (Playwright 1.58.2; Python 3.12).
Não exija Node 22 no Boxd porque o workflow consultado não fixa major;
não exija Playwright/Chromium nem linkedom de todo worker. O PR #4 da extensão
Decks fixa Node 22 e sua própria dependência Playwright 1.66.1, distinta do Boxd.

## Preparação explícita (somente após aprovação)

**Fedora / PC:** estes são exemplos manuais, não comandos que o preflight
executa. Não altere o PC de Clara sem ela autorizar. Use um ambiente isolado
e as distribuições oficiais, sem misturar versões do sistema e do worker.

~~~sh
# Apenas se a pessoa autorizar instalação desses componentes no Fedora.
sudo dnf install python3 git java-21-openjdk-devel
# Para o repo que usa JDK 17, em vez disso:
sudo dnf install java-17-openjdk-devel

# Se o SDK oficial correspondente já estiver extraído:
export PATH="/caminho/flutter-3.50.3/bin:$PATH"
export JAVA_HOME="/caminho/jdk-aprovado"
export PATH="$JAVA_HOME/bin:$PATH"
export ANDROID_HOME="/caminho/android-sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
~~~

Baixe Flutter pela [documentação oficial de instalação](https://docs.flutter.dev/install)
e Node 22 pela [distribuição oficial](https://nodejs.org/), somente quando
autorizado. Depois de preparar o ambiente, a execução dos comandos de build
e resolução do repositório é uma etapa distinta. Não execute este bloco
automaticamente em todos os workers.

~~~sh
# Em checkout descartável, com a ferramenta já preparada:
flutter pub get
# Em Miau Decks, com a versão Node 22 já selecionada:
npm ci --ignore-scripts
~~~

**Cloud/CI:** prefira runner Linux x86_64 descartável com cache preparado.
As ações atuais setup-java, flutter-action e setup-node selecionam as
versões acima. Para Android, instale manualmente **somente** os pacotes
revisados, com autorização específica e em SDK descartável; o exemplo não
implica permissão para aceitar licenças, apagar SDKs ou usar credenciais.

~~~sh
# Substitua valores pelos pins do checkout; não execute placeholders.
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" \
  'platform-tools' 'emulator' \
  'platforms;android-<compile-api>' 'build-tools;<versao>' \
  'system-images;android-<image-api>;google_apis;x86_64'
# Só quando o perfil exige NDK:
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" 'ndk;<versao>'
~~~

Não use chmod em /dev/kvm, sudo, regras udev ou mudanças de driver como
tentativa de desbloquear a VM do worker. Não use fallback de CPU nem
SwiftShader automaticamente. Um crash do renderer pode ocorrer mesmo se
o SDK, a imagem e KVM estiverem presentes. O workflow screenshots do Boxd
historicamente escolhe swiftshader_indirect, e os demais podem ter outros
defaults: o preflight não os reescreve nem afirma que algum modo funciona
na cloud. Se não houver GPU host acessível, encaminhe a execução para runner
já validado, ou peça aprovação para **uma** prova descartável, registrando
renderer, imagem, boot e resultado. KVM acessível e nó DRI são condições
necessárias deste perfil de worker, não prova de aceleração/renderização.
O APK só é validado quando o teste real termina; no aparelho físico, outra
prova ainda é necessária.

Preparação do browser Boxd (apenas no ambiente descartável aprovado; a CI
atual usa esse prefixo temporário):

~~~sh
python3 -m pip install Pillow
npm install --prefix "$RUNNER_TEMP/miau-browser" playwright@1.58.2
"$RUNNER_TEMP/miau-browser/node_modules/.bin/playwright" install --with-deps chromium
~~~

No checkout descartável da extensão Decks, com Node 22 pronto, o fluxo
revisado do PR #4 utiliza:

~~~sh
cd /caminho/miau-decks/extension
npm ci --ignore-scripts
./node_modules/.bin/playwright install --with-deps chromium
~~~

Não repita download bloqueado, não tente instalar Chromium por uma fonte
alternativa e não execute instaladores no preflight. O verificador observa
metadados e cabeçalho ELF; não detecta todas as bibliotecas de runtime,
drivers, cache Gradle/pub integral, nem substitui o teste de lançamento
real. Para Miauyomi, mantenha o wrapper Gradle do checkout (não use Gradle
global); qualidade confere Java/javac e presença do wrapper, não prova
dependências resolvidas. Outros perfis podem ser incorporados após revisar
seus workflows; o Miau Coordenador apenas consome o JSON nesta etapa.

## Saída para o Miau Coordenador

Use --json para um objeto único com schema_version=1, repo, mode, status,
exit_code, checks (check, status, expected, actual, action) e
validation=preflight_only_not_tested. O preflight não inclui caminhos
locais, variáveis de ambiente, tokens, stderr bruto ou credenciais. Os
subprocessos de versão recebem ambiente mínimo, timeout de cinco segundos
e stdin fechado. Não há execução de gerenciadores de pacote, Gradle,
emulador, adb ou browser.

| Exit | Interpretação | Ação do worker/coordenador |
| --- | --- | --- |
| 0 | ready_for_attempt | Pré-requisitos observados presentes; só executar a tarefa autorizada. |
| 2 | blocked | Falta pré-requisito, pin diverge ou configuração inválida; listar itens e aguardar decisão. |
| 3 | blocked | Erro inesperado de inspeção; parar, informar e pedir autorização para investigar. |
| 2 (argparse, sem JSON) | Comando inválido/perfil não suportado | Corrigir a seleção com a pessoa; não rodar teste. |

Nenhuma saída equivale a CI verde, APK aprovado, prova física,
disponibilidade de credenciais ou autorização de produção. 
