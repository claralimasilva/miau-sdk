# Termos e privacidade · integração opcional

O SDK oferece uma tela e um registro, não documentos jurídicos prontos. Cada
app fornece os Termos de Uso e o Aviso de Privacidade vigentes, com endereços
HTTPS estáveis e versões próprias. Quem mantém o app decide quando é preciso
reapresentar cada documento e aumenta sua versão quando o conteúdo muda.

| O que a tela registra | O que não significa |
| --- | --- |
| Aceite dos Termos de Uso, com versão e data | Consentimento para qualquer uso de dados |
| Ciência do Aviso de Privacidade, com versão e data | Escolha de base legal ou conformidade completa com a LGPD |

Não adicione marketing, medição opcional ou outras escolhas de dados a essas
duas caixas. Se o app oferecer algo opcional, faça em uma tela ou ação separada,
com finalidade específica, desativada inicialmente e com forma de recusar ou
alterar sem perder a conta ou o acesso por isso. O SDK não marca nem guarda
consentimentos opcionais. A revisão dos textos e do tratamento de dados é
responsabilidade de quem opera o produto; a tela não faz essa revisão.

## 1. Configure os documentos do seu app

```dart
final documents = MiauLegalDocuments(
  termsVersion: '1',
  termsUrl: Uri.https('app.example', '/termos'),
  privacyVersion: '1',
  privacyUrl: Uri.https('app.example', '/privacidade'),
);
```

Substitua os endereços do exemplo. Forneça um callback `openDocument(Uri)`
que abre o link (por exemplo, via navegador) e retorna `false` se não
conseguir. O SDK não abre páginas automaticamente. Os dois links estão
disponíveis antes do botão Continuar; testar abertura e leitura em Android
e web é parte da integração.

## 2. Cadastro novo

Antes de efetivar o cadastro, apresente `MiauLegalForm` como uma rota ou tela.
Use o callback de submissão como parte da confirmação de cadastro. Gravar
o registro de um cadastro só é possível depois de o app obter um ID estável
da conta; os valores digitados ou os cliques, sozinhos, não criam um registro
daquela conta.

```dart
MiauLegalForm(
  documents: documents,
  onOpenLink: openDocument,
  onCancel: closeSignup,
  onSubmit: (record) async {
    final accountId = await completeSignup();
    await legalStorage.write((appId: 'meu-app', accountId: accountId), record);
    finishSignup();
  },
)
```

As funções são pontos de integração do app. Se `completeSignup` não puder
retornar um ID ainda (por exemplo, confirmação de e-mail ou OAuth), o app pode
concluir o registro na primeira sessão identificada, pelo guard abaixo. Se a
conta for criada mas a gravação local falhar, preserve a sessão identificada e
repita só a gravação, ou use o guard na primeira sessão para registrar de novo.
Não dispare cadastro repetido por causa de falha ao salvar o registro. O
exemplo não substitui o controle de idempotência do app. Não reutilize o aceite
de uma conta em outra.

## 3. Login, restauração de sessão e mudança de versão

`MiauLegalGate` é opcional. Use-o nas áreas que dependem da conta, **depois** de
resolver a sessão, e não como bloqueio global do modo visitante. Passe um
armazenamento persistente por app; a identidade desse objeto deve ser estável
durante a vida do widget.

```dart
MiauLegalGate(
  scope: accountId == null ? null : (appId: 'meu-app', accountId: accountId),
  documents: documents,
  storage: legalStorage,
  onOpenLink: openDocument,
  onUseAsGuest: disconnectAndKeepLocalData,
  child: content,
)
```

- Com escopo nulo, o guard apresenta o conteúdo direto e não acessa o
  armazenamento. Sair do fluxo não deve apagar o que já existe no dispositivo.
- Ao entrar, trocar conta ou restaurar a sessão, o app deve informar o
  `accountId` real (não e-mail). No refresh de política, passe o novo objeto de
  documentos com a versão alterada; a caixa do documento que não mudou
  preserva sua data anterior.
- Enquanto não houver registro válido para o novo escopo ou versão, o guard
  não apresenta o conteúdo dependente da conta. Se não conseguir consultar ou
  salvar, o guard informa o problema, não simula aceite nem envia dados. A
  opção **Usar sem conta** delega ao app encerrar a sessão sem apagar dados.
- Não extrapole para aceite em outro aparelho: o SDK salva no backend de
  armazenamento que o app injeta. Um armazenamento puramente local não é
  sincronização, trilha inviolável ou prova de identidade.

## 4. Armazenamento injetável

Implemente `MiauLegalStorage` usando armazenamento local escolhido pelo app.
Separe os registros por **app + ID opaco da conta**, serialize com `toJson()`
e reconstrua com `MiauLegalRecord.fromJson()`. Por exemplo, com uma camada KV
já existente no app:

```dart
String legalKey(MiauLegalScope scope) =>
    'legal.v1:${Uri.encodeComponent(scope.appId)}:'
    '${Uri.encodeComponent(scope.accountId)}';

// read: kv.read(legalKey(scope)); null quando não existir.
// write: grave jsonEncode(record.toJson()) em uma operação e aguarde sucesso.
```

Caso use chaves concatenadas, empregue um separador que não possa ocorrer em
nenhum componente (por exemplo, `:` fora de `Uri.encodeComponent`), ou serialize
o par como JSON. Não guarde e-mail, finalidade opcional ou textos dos documentos
nesse registro. Relógio e armazenamento locais podem ser alterados pelo usuário.
Não é necessário criar tabela ou migração do Supabase para integrar esta versão.
