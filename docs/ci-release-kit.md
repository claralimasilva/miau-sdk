# Kit inicial: testes Flutter e release Android

O workflow comum faz **só verificação**. Não assina, publica, dispara deploy,
grava na branch nem pede segredos. Os apps continuam donos do APK e do canal.

## 1. Piloto em modo paralelo

Comece rodando no PR, **sem substituir os checks obrigatórios existentes**.
Fixe o SHA completo do kit após revisar o PR; não use `@main`.

```yaml
name: Flutter compartilhado
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  flutter:
    uses: claralimasilva/miau-sdk/.github/workflows/flutter-quality.yml@SHA_COMPLETO_REVISADO
    with:
      flutter_version: '3.50.3'
      enforce_lockfile: true # só se este app já commita pubspec.lock
```

O fluxo fixa a versão do Flutter (e usa o Dart daquele SDK), formata sem
escrever, analisa e roda testes. O cache acelera instalação, **não** representa
um resultado de teste. Mantenha smoke Android, web, SQL, lint adicional ou
outros checks próprios do app em paralelo. A primeira adoção não muda regras
de branch, segredos nem publicação.

## 2. Revisar a evidência em modo observação

`scripts/quality_evidence.py` é uma ferramenta **read-only**, não é ligada
automaticamente ao workflow acima. Use em um workflow confiável do app, em
checkout exato e limpo, com o script pinado e critérios revisados. No primeiro
piloto, registre o resultado como diagnóstico e rode todos os testes de
qualquer forma. Requer `gh` e credencial de leitura para Contents e Actions;
não envie token para código de PR/fork que não foi revisado.

```bash
decision=$(timeout 30s python3 caminho-pinado/scripts/quality_evidence.py \
  --repository "$GITHUB_REPOSITORY" \
  --workflow-id 12345678 \
  --job 'flutter / quality') || decision=rerun
printf 'Comparação de qualidade (observação): %s\n' "$decision"
# O piloto ainda executa seus testes, inclusive quando a decisão é match.
```

A ferramenta só diz `match` quando a API GitHub confirma um run concluído com
sucesso de **push** na branch padrão protegida do mesmo repositório, no ID
numérico de workflow autorizado. Confere a **árvore Git completa** do commit
do run, o job e as quatro etapas reais (dependências, formato, análise e
testes) na mesma tentativa; etapa pulada ou job ambíguo não conta. Ausência,
erro de API ou timeout dá `rerun`; falha do próprio comando também deve
mandar rodar testes. Nenhum arquivo de prova enviado pelo PR, subconjunto de
pastas ou conclusão de outro job basta. Use apenas workflow direta e
revisadamente ligado a esses checks; não use este resultado para autorizar
publicação ou para burlar checks de branch.

**Não remove reexecução PR → main.** O Treino já usa uma prova assinada
(árvore exata testada, associada ao run de PR) e deve preservá-la. O eventual
reuso dessa prova em outros apps é um passo separado, com verificação de
proveniência, tentativas e configuração exata; não use esta ferramenta para
substituí-la. O Miauboxd usa outra prova: o hash da árvore Git mais o
`pubspec.lock` resolvido, publicado como artefato pela PR e conferido na
publicação (`scripts/ci_decisions.py`). Exige merge commit; squash e rebase
validam tudo de novo. Veja [CI e publicação](padroes-tecnicos.md#6-ci-e-publicação).

## 3. Release: bloqueios que cada app preserva

- [ ] Separar a publicação do workflow de teste; disparar somente no evento,
  branch/canal e identidade já autorizados pelo app. Verifique teste
  bem-sucedido para o checkout/tag a publicar; mudança na árvore Git inteira
  (incluindo assets/workflows) torna a evidência anterior insuficiente.
- [ ] Conferir que `applicationId` e certificado do APK continuam iguais ao
  canal existente. Use `apksigner verify --print-certs` e compare a impressão
  SHA-256 com a referência autorizada do app; avalie uma rotação separadamente.
  Confirme `versionCode` maior que a versão distribuída e nome/versão coerentes.
  Nunca trate APK de preview, debug ou assinado com outra chave como oficial.
- [ ] Subir APK e checksum pelo fluxo existente do app. No GitHub, confirme
  tag/canal oficial, release publicado (não draft nem pre-release), nome e
  presença do asset esperado. Baixe pelo link que o app realmente abrirá e
  confira o SHA-256 dos bytes com o checksum calculado no build assinado;
  confirme novamente certificado e identidade quando possível.
- [ ] Só depois atualizar o `version.json` servido ao app. Ele deve apontar
  para o APK verificado da mesma tag/canal e declarar as mesmas versões.
  Confira o URL final e mantenha o manifesto anterior se qualquer etapa falhar.
  Não substitua publicação por upload informal do artefato de CI.

## Primeiros pilotos

- **Crochê:** rodar qualidade em paralelo primeiro. Preservar validação de
  certificado e `version.json` existente. Comparar em modo observação sem
  alterar o fluxo que publica.
- **Treino:** manter a prova autenticada e os checks atuais. Comparar
  observação; ao planejar adoção, revisar a verificação de mudanças no
  release para comparar árvore integral, nunca remover o gate da main.

## 4. Mudanças só de CI não precisam gerar outro APK

A prática saiu do [PR #45 do Miau Crochê](https://github.com/claralimasilva/miau-croche/pull/45).
O SDK oferece `scripts/release_scope.py` como **filtro negativo**, opcional
e somente leitura. Ele não torna elegível um release e não muda os workflows
de nenhum app. Checks do PR e checks exigidos na main continuam rodando.

**Onde entra:** só no caminho existente de publicação Android de produção,
depois da decisão de evento/branch, antes de qualquer build assinado, envio ou
atualização de versão. Se a assinatura exige um ambiente protegido, pode rodar
num job anterior **sem segredos**, para dispensar a assinatura apenas quando
tiver certeza de que o push foi exclusivamente de CI. A aprovação, a
verificação de qualidade, o certificado, o canal e todas as demais barreiras
do job de publicação continuam obrigatórios quando ele for executado.

**O que o filtro compara:** um push protegido no ref de release configurado,
checkout no SHA do evento e um SHA anterior real e ancestral. O diff é entre
as duas árvores completas, **sem renomeamentos** (mover do CI para o app
conta o caminho antigo e o novo), com nomes separados por NUL. Só imprime
`skip` se houver mudanças e todas estiverem na lista de caminhos exatos
revisada pelo app. Espaços, tab e quebras de linha nos nomes não viram
arquivos extras. Mudança mista, histórico raso/indisponível, ref diferente,
erro e execução manual dizem `continue`: siga apenas o fluxo normal já
autorizado. Não interpretar `continue` como permissão para publicar.

Exemplo de etapa de observação, usando uma cópia do script do SDK **pinada
em SHA revisado** e o checkout do app (histórico suficiente, por exemplo
`fetch-depth: 0`). A lista abaixo é ilustrativa, não uma regra para todos
os apps:

```yaml
- name: Considerar escopo do push de produção
  id: release_scope
  env:
    EVENT_NAME: ${{ github.event_name }}
    TARGET_REF: ${{ github.ref }}
    REF_PROTECTED: ${{ github.ref_protected }}
    BEFORE_SHA: ${{ github.event.before }}
    HEAD_SHA: ${{ github.sha }}
  run: |
    decision=$(timeout 35s python3 caminho-pinado/scripts/release_scope.py \
      --event "$EVENT_NAME" --ref "$TARGET_REF" --release-ref refs/heads/main \
      --protected "$REF_PROTECTED" --before "$BEFORE_SHA" --head "$HEAD_SHA" \
      --ci-only '.github/workflows/quality-checks.yml') || decision=continue
    if [[ "$decision" == skip ]]; then
      echo 'skip_android_release=true' >> "$GITHUB_OUTPUT"
    else
      echo 'skip_android_release=false' >> "$GITHUB_OUTPUT"
    fi
```

Na primeira adoção, compare o resultado com pushes conhecidos em checkout
local e registre-o sem pular nada. Depois da revisão, acrescente o filtro como
condição **adicional** às condições de produção: uma saída explícita
`skip_android_release=true` é a única que omite o novo APK. Não mova essa
condição para um workflow de teste, não autorize jobs por fallback e não
ignore cancelamentos, checks falhos ou aprovações pendentes. Disparo manual e
mudanças reais de app mantêm suas regras existentes. Não use uma pasta
inteira (nem `.github/**`): arquivos de assinatura, build, release, políticas,
manifestos, dependências, recursos e código do app não entram nessa lista.

### Nota de triagem para Android

No Miauyomi, separar etapas deixou mais claro se o erro vinha de teste, da
compilação Kotlin/Java, de montar o APK ou de assinar/verificar o resultado.
Vale dar nomes próprios a essas etapas e reproduzir a primeira que falhar.
O SDK não impõe limites de memória, versões de Kotlin/Gradle ou flags
específicas do Miauyomi. Não remova testes ou verificações de assinatura
para ocultar uma falha.

## 5. Conferir tag antes de compilar um APK oficial

Use `scripts/release_tag_preflight.py` **depois** das regras existentes de
elegibilidade e da escolha da próxima versão, mas **antes** de configurar
Gradle ou gerar o APK. Serve para fluxos que **criam** a tag na publicação,
não para pipelines acionados por uma tag já criada. Faça checkout do SHA
exato do build e use o `origin` confiável do próprio app, com acesso apenas
de leitura nesse job. Execute uma cópia do script pinada em SHA revisado.

```yaml
- name: Verificar tag de publicação antes do APK
  id: release_tag
  env:
    RELEASE_TAG: ${{ steps.version.outputs.tag }}
    RELEASE_SHA: ${{ github.sha }}
    GIT_TERMINAL_PROMPT: "0"
  run: |
    rc=0
    decision=$(python3 caminho-pinado/scripts/release_tag_preflight.py \
      --tag "$RELEASE_TAG" --head "$RELEASE_SHA") || rc=$?
    if [[ "$rc" == 0 && "$decision" == proceed ]]; then
      echo 'new_apk=true' >> "$GITHUB_OUTPUT"
    elif [[ "$rc" == 0 && "$decision" == already_tagged ]]; then
      echo 'new_apk=false' >> "$GITHUB_OUTPUT"
      echo 'Sem APK novo: a tag já aponta para este commit.' >> "$GITHUB_STEP_SUMMARY"
    else
      if [[ "$decision" == collision ]]; then
        echo 'Sem APK novo: a tag pertence a outro commit. Confira a próxima versão.' >> "$GITHUB_STEP_SUMMARY"
      else
        echo 'Sem APK novo: não foi possível confirmar a tag no remoto.' >> "$GITHUB_STEP_SUMMARY"
      fi
      exit 1
    fi
```

Faça o build/publish depender do sucesso da etapa **e** de
`new_apk == 'true'`, além dos gates atuais. Se o fluxo do app já pulou
o APK por escopo/versão inalterada, escreva **“Sem APK novo”** com o motivo
no resumo desse caminho também. Não silencie erros sob esse rótulo.

A tag é consultada no remoto (`git ls-remote`, inclusive tags anotadas),
não no cache do checkout. Tag no mesmo SHA significa só **não compilar de
novo**: não confirma release nem assets publicados. Recuperação de
publicação parcial deve verificar os assets já produzidos e nunca substituir
uma tag. Tag em outro SHA e acesso remoto incerto bloqueiam o build. Uma
tag livre não reserva o nome nem autoriza publicação: mantenha a concorrência,
a nova checagem imediatamente antes de publicar e as barreiras de assinatura,
código de versão crescente e manifesto só após o APK oficial.

- **Miaugic:** rode após o cálculo automático da tag do PR #17; a execução
  que tentou reutilizar `v1.0.2` compilou antes de descobrir o conflito.
- **Miauyomi:** mantenha o planejamento antes do build e a tag com prefixo
  `miauyomi-`; acrescente o resumo explícito de publicação pulada. Run
  verde sem build/publicação não deve ser anunciado como atualização.
