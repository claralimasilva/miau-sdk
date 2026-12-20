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
substituí-la.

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
