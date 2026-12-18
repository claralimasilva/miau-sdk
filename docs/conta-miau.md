# Conta Miau (adesão opcional)

O módulo coordena a interface de entrada e cadastro. Ele não cria projeto Supabase, não busca contas por e-mail, não guarda tokens e não altera automaticamente os apps existentes. Continue usando a API, o armazenamento seguro e as rotas web/Android de cada app. É possível usar o app como visitante, sem sessão anônima remota.

## Ligação com um app existente

Crie um `MiauAccountController` por cliente/superfície de conta. A interface consulta `state` depois de aguardar cada ação; `busy` evita operações concorrentes. Ligue `MiauAccountHooks` aos métodos do app, por exemplo, no cliente já usado pelo Miauboxd:

| Hook | Responsabilidade que fica no app |
| --- | --- |
| `readSession` | Recuperar a sessão existente e devolver somente o sujeito verificado pelo provedor (`MiauAccountIdentity.id`), ou `null`. E-mail é opcional e só para exibição. |
| `signIn`, `signUp` | Chamar a entrada e o cadastro existentes. No cadastro, retornar `true` só quando o servidor já abriu a sessão e `false` quando precisa confirmar. Se o backend retornar `email_not_confirmed` na entrada, traduzi-lo para `MiauAccountFailure(MiauAccountError.emailNotConfirmed)` para abrir a etapa do código. |
| `confirmSignup`, `resendSignup` | Confirmar código/reenviar com o tipo apropriado, mantendo a configuração atual de e-mail. O módulo vincula o código ao endereço da etapa aberta. |
| `requestRecovery`, `resetPassword` | Usar os endpoints de recuperação existentes. Mostrar uma resposta genérica; usar a credencial de recuperação isoladamente, sem ativar sessão persistente ou disparar backup. Depois de redefinir, pedir login. |
| `browser` (opcional) | Reusar `beginOAuth`, `completeOAuth` e `cancelOAuth`. Usar o navegador/retorno que o app já tem (Google ou portal central). O cliente existente é responsável por validar URI exata, estado, PKCE, validade, uso único e sessão final. |
| `signOut` | Executar as proteções de saída e limpeza já existentes, inclusive cancelar OAuth pendente. Backups/restauração e migração de dados locais continuam decisões do app. |

No início, chame `restoreSession()`. Para abrir o fluxo central, lance a URI de `beginBrowserSignIn()` e encaminhe o retorno confiável do roteador para `completeBrowserSignIn(uri)`, inclusive depois de uma reabertura. O módulo não interpreta o retorno nem inicia o navegador sozinho. Se o lançamento falhar, chame `cancelBrowserSignIn()`. Use `continueAsGuest()` somente para o modo local: ele não encerra uma sessão existente.

`awaitingEmailConfirmation` e `awaitingRecoveryCode` são estados diferentes; encaminhe o código para `confirmEmail` ou `resetPassword` somente no fluxo correspondente. Não persista os campos de senha, código ou endereço pendente pelo SDK. Abra a interface de backup apenas depois de uma sessão autenticada e com os controles existentes do app.

A validação local de cadastro/nova senha usa mínimo de oito caracteres por padrão. Configure `minNewPasswordLength` para acompanhar a política do app; o backend ainda decide. Login não herda a exigência de senha nova. O endereço inicial do navegador precisa ser HTTPS sem usuário/senha na URL; o adaptador continua responsável por escolher o endpoint correto.

## Segurança da identidade

O e-mail informado ou exibido nunca autoriza vinculação ou transferência. A conta só muda quando o cliente de autenticação confirma o sujeito; apps que usam o mesmo Supabase devem deixar as regras de [vinculação de identidade do provedor](https://supabase.com/docs/guides/auth/auth-identity-linking) a cargo desse projeto. A recuperação isolada é importante mesmo quando o backend de OTP puder emitir uma sessão; consulte [verifyOtp no Flutter](https://supabase.com/docs/reference/dart/auth-verifyotp) e preserve a implementação protegida do app. O SDK não recebe chave de serviço, token de acesso ou credencial de produção.

Os testes do SDK usam hooks falsos para verificar os estados e a persistência sob responsabilidade do host. Antes de integrar um app, valide web/Android reais com um ambiente autorizado: Google, código de cadastro, recuperação sem sessão, visitante sem internet e saída/backup.
