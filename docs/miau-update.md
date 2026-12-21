# Atualização Android opcional

O SDK não consulta servidores ao importar ou criar o cliente. Só habilite este módulo nos apps Android que distribuem APK fora da Play Store. O padrão é baixar o APK no app, mostrar o progresso e abrir somente a confirmação nativa do Android, como no Miau Treino. O SDK recebe um adaptador nativo do app e não abre a página da release como alternativa. Na PWA, em debug e nas demais plataformas, o cliente padrão retorna `unsupported`. Publique o web app pelo fluxo próprio e nunca ofereça APK na versão web.

~~~dart
final updates = MiauUpdateClient(
  config: MiauUpdateConfig(
    packageName: 'com.clara.miaugic',
    owner: 'claralimasilva',
    repository: 'miaugic',
    apkAsset: 'miaugic.apk',
  ),
  isEnabled: () => preferencias.atualizacoesAtivas,
  readPackage: () async {
    final info = await PackageInfo.fromPlatform(); // Dependência do app
    return MiauInstalledBuild(
      packageName: info.packageName,
      version: info.version,
      versionCode: int.tryParse(info.buildNumber),
    );
  },
  fetchManifest: fetchPublicMiauManifest,
  androidUpdate: downloadVerifiedApkAndOpenAndroidInstaller,
);

final resultado = await updates.check(); // Pode ser chamado no app/resume.
// Em Configurações: await updates.check(manual: true);
// Só no onPressed do botão "Baixar APK" do aviso:
// await updates.downloadAndInstall(resultado, onProgress: atualizarProgresso);
~~~

Mantenha uma única instância para aproveitar o cache em memória e a deduplicação de chamadas em andamento. O cliente respeita 6 horas após uma resposta bem-sucedida e 15 minutos após falha. A verificação manual ignora o cache comum, mas respeita `Retry-After` em 429/503. Um problema de rede não deve bloquear abertura do app.

## Manifestos e canais

- Oficial: `https://github.com/<dono>/<repo>/releases/latest/download/version.json`, ou com `officialFeed: MiauUpdateFeed.githubPages`: `https://<dono>.github.io/<repo>/version.json`.
- Beta público opcional: `betaEnabled: true` habilita `check(channel: MiauUpdateChannel.beta)`, consultando `https://<dono>.github.io/<repo>/version-beta.json`. Só oferece versões pré-release como `1.2.0-beta.2`. O canal oficial não aceita beta. Persista a escolha beta separadamente no app e mostre o canal no aviso.
- Manifesto recomendado: `{"version":"1.2.0","versionCode":10200,"apkUrl":"https://github.com/<dono>/<repo>/releases/download/v1.2.0/<app>.apk"}`. Use a tag e o nome exatos. Só ofereça código Android maior, sem reduzir a versão. `notes`, `checksumUrl`, `sha256` e `signingCertificateSha256` são metadados opcionais.
- Formato legado `schema: 1` + `tag: "v1.2.0"`: Treino/Remédios não têm código, e versões antigas do Crochê podem ter `versionCode: 0`. Use `allowLegacyWithoutVersionCode: true` só enquanto migrar um app oficial. Nessa configuração, o SDK exige versão semântica estritamente maior quando não tem código. Prefira publicar o código real.
- Remédios usa `apkAsset: 'miau-remedios-{version}.apk'`. Um parser alternativo pode adaptar campos, mas não pode mudar a origem esperada do APK.

`fetchPublicMiauManifest` não aceita credenciais. Valida HTTPS, tamanho, prazo e redirecionamento do GitHub para a release correspondente ou CDN oficial de assets; feeds Pages e Vercel dedicados não redirecionam. Ao trocar o adaptador, mantenha os mesmos limites e não envie cookies, cabeçalhos de autenticação ou fichas de acesso. Ele não autentica repositórios privados.

Para uma beta privada, distribua a partir de um canal privado autorizado ou ofereça um APK privado separadamente; não inclua PAT, chave de release, segredo de build nem token GitHub no app, URI ou manifesto. Uma URL de release privada pode retornar 404, mesmo com a tag correta. Não disponibilize a beta privada por conta da configuração acima. A instalação por cima de uma versão existente exige mesmo ID de pacote, mesma chave de assinatura e código Android maior. Os hashes declarados no manifesto não significam que o SDK verificou os bytes do APK aberto; a instalação continua sob controle do Android.

## Ajustes e aviso ao abrir

Em Ajustes, use `MiauUpdateSettings(client: updates)` para exibir a versão instalada, a última versão consultada e o botão de verificar. Ele não aparece fora dos builds Android compatíveis. Use a mesma instância do cliente no aviso e na tela de Ajustes. Um erro de rede não equivale a estar atualizado e não impede o uso offline.

Para avisar dentro do app, crie um `MiauUpdateNotice(client: updates, wasShown: ..., markShown: ...)` por cliente. Implemente os callbacks com armazenamento local, usando a chave completa fornecida. Depois do primeiro frame, ou no retorno ao app, chame `checkAndNotify` sem bloquear a tela. O callback recebe a versão e deve retornar `true` só se mostrou o aviso (por exemplo, com um SnackBar e ação para abrir Ajustes). Retorne `false` se a tela não está mais disponível. A consulta compartilha cache com Ajustes, e o aviso é registrado uma vez por pacote, versão, build e canal. Não há notificação em segundo plano, permissão extra nem instalação automática.

## Repositório privado e atualização do feed

Para manter o APK privado e consultar apenas a versão, configure `publicVersionUri` com o endereço fixo de um projeto Vercel dedicado, no formato `https://seu-app-versao.vercel.app/version.json`. Use o mesmo `manifestApp` na publicação e no app (quando omitido, é o nome do repo). Para tags como `miauyomi-v2.0.0`, configure `versionTagPrefix: 'miauyomi-v'`. O feed oficial aceita somente os quatro campos abaixo, stable com código Android real e ascendente. Não aceita URL de download, tokens, notas ou redirecionamentos. O feed anuncia apenas a versão: o adaptador deve baixar por uma entrega privada autenticada, com autorização para o APK exato. Sem entrega autorizada, o download fica indisponível; não abre o GitHub como fallback.

~~~json
{"schema":1,"app":"seu-app","tag":"v1.2.0","versionCode":10200}
~~~

O cliente assume que o feed anuncia apenas artefatos publicados. No workflow do app, avance o feed **depois** de publicar a release estável não rascunho e baixar de volta o asset oficial. Confira o SHA-256 desse arquivo, ID do pacote, versão/código Android e certificado com `apksigner verify`, usando a impressão digital esperada definida fora do APK. Se o upload ou qualquer verificação falhar, mantenha a versão anterior. Uma tag sozinha não conta como publicação. As credenciais de CI ficam no servidor, e o deploy do feed publica só o JSON. O SDK não altera releases, não valida os bytes do arquivo no navegador e não instala o APK.

## Contrato do adaptador Android

- Receba somente a release validada pelo cliente. Faça download em armazenamento privado e informe progresso de 0 a 1 (ou null se o tamanho for desconhecido). Limite tamanho e tempo; descarte o arquivo parcial ou inválido. Para releases públicas, use HTTPS e só aceite os redirecionamentos esperados do GitHub para o asset oficial; não encaminhe autorização a outro host.
- É responsabilidade do adaptador comparar SHA-256 com o digest oficial, examinar o APK completo e conferir pacote, versão e código esperados, código maior que o instalado e o certificado contra o app instalado ou uma impressão digital fixada e confiável. Em manifestos legados exija a versão e confira que o código real do APK aumenta. Nunca trate o hash de um manifesto como verificação dos bytes por si só. Falhe de forma segura quando não puder validar.
- Exponha somente o APK verificado ao instalador via URI de conteúdo temporário ou PackageInstaller. Deixe confirmação e permissões com o Android; não instale silenciosamente. Valide outra vez se o APK for preparado para instalar mais tarde.
- Para repositórios privados, use entrega autenticada com autorização por usuário e aplicativo, endpoint próprio e de escopo restrito e resposta de curta duração. Nunca embuta um token GitHub, segredo do servidor ou credenciais de assinatura. Repositório privado não significa que o APK pode ser redistribuído em um local público.
- Sucesso no callback significa que a confirmação nativa foi solicitada, não que o usuário aceitou ou que o Android instalou. Use MiauUpdateSettings para o progresso; integrações antigas de openApk são legadas e não são chamadas pelo componente.
