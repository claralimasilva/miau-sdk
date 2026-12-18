# Atualização Android opcional

O SDK não consulta servidores ao importar ou criar o cliente. Só habilite este módulo nos apps Android que distribuem APK fora da Play Store. Ele não baixa nem instala APKs: **o botão que o app oferece** abre externamente o endereço do arquivo em uma release validada. Na PWA, em debug e nas demais plataformas, o cliente padrão retorna `unsupported`. Publique o web app pelo fluxo próprio e nunca ofereça APK na versão web.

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
  launch: (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

final resultado = await updates.check(); // Pode ser chamado no app/resume.
// Em Configurações: await updates.check(manual: true);
// Só no onPressed do botão "Baixar APK" do aviso:
// await updates.openApk(resultado);
~~~

Mantenha uma única instância para aproveitar o cache em memória e a deduplicação de chamadas em andamento. O cliente respeita 6 horas após uma resposta bem-sucedida e 15 minutos após falha. A verificação manual ignora o cache comum, mas respeita `Retry-After` em 429/503. Um problema de rede não deve bloquear abertura do app.

## Manifestos e canais

- Oficial: `https://github.com/<dono>/<repo>/releases/latest/download/version.json`, ou com `officialFeed: MiauUpdateFeed.githubPages`: `https://<dono>.github.io/<repo>/version.json`.
- Beta público opcional: `betaEnabled: true` habilita `check(channel: MiauUpdateChannel.beta)`, consultando `https://<dono>.github.io/<repo>/version-beta.json`. Só oferece versões pré-release como `1.2.0-beta.2`. O canal oficial não aceita beta. Persista a escolha beta separadamente no app e mostre o canal no aviso.
- Manifesto recomendado: `{"version":"1.2.0","versionCode":10200,"apkUrl":"https://github.com/<dono>/<repo>/releases/download/v1.2.0/<app>.apk"}`. Use a tag e o nome exatos. Só ofereça código Android maior, sem reduzir a versão. `notes`, `checksumUrl`, `sha256` e `signingCertificateSha256` são metadados opcionais.
- Formato legado `schema: 1` + `tag: "v1.2.0"`: Treino/Remédios não têm código, e versões antigas do Crochê podem ter `versionCode: 0`. Use `allowLegacyWithoutVersionCode: true` só enquanto migrar um app oficial. Nessa configuração, o SDK exige versão semântica estritamente maior quando não tem código. Prefira publicar o código real.
- Remédios usa `apkAsset: 'miau-remedios-{version}.apk'`. Um parser alternativo pode adaptar campos, mas não pode mudar a origem esperada do APK.

`fetchPublicMiauManifest` não aceita credenciais. Valida HTTPS, tamanho, prazo e redirecionamento do GitHub para a release correspondente ou CDN oficial de assets; feeds Pages não redirecionam. Ao trocar o adaptador, mantenha os mesmos limites e não envie cookies, cabeçalhos de autenticação ou fichas de acesso. Ele não autentica repositórios privados.

Para uma beta privada, distribua a partir de um canal privado autorizado ou ofereça um APK privado separadamente; não inclua PAT, chave de release, segredo de build nem token GitHub no app, URI ou manifesto. Uma URL de release privada pode retornar 404, mesmo com a tag correta. Não disponibilize a beta privada por conta da configuração acima. A instalação por cima de uma versão existente exige mesmo ID de pacote, mesma chave de assinatura e código Android maior. Os hashes declarados no manifesto não significam que o SDK verificou os bytes do APK aberto; a instalação continua sob controle do Android.
