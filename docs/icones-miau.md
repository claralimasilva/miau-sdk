# Referências de ícones dos Miau Apps

Estes sete ícones são referências visuais de launchers oficiais no código-fonte da família Miau, em revisões fixas. Consulte-os antes de desenhar um ícone para um projeto novo ou trocar um ícone existente. A galeria não substitui os arquivos de produção nem certifica o ícone de um APK já instalado; o launcher adaptativo pode aplicar máscaras, fundos e margens diferentes.

| App | Referência | Origem e dimensões |
| --- | --- | --- |
| Miau Remédios | <img src="assets/icones-miau/miau-remedios.png" width="96" alt="Ícone oficial Miau Remédios"> | [Fonte no commit fixo](https://github.com/claralimasilva/miau-remedios/blob/bbc09a00af751e51ac51005f2cfa9d3bf64ac1ab/android-res/mipmap-xxxhdpi/ic_launcher.png) · 192 × 192 px · Launcher legado (mipmap), também presente no template Android. |
| Miau Crochê | <img src="assets/icones-miau/miau-croche.webp" width="96" alt="Ícone oficial Miau Crochê"> | [Fonte no commit fixo](https://github.com/claralimasilva/miau-croche/blob/58e4c9f0430d5d042b82a39a7cf94edd1c51d1ad/android/app/src/main/res/drawable-nodpi/miau_croche_launcher.webp) · 192 × 192 px · Arte de foreground do launcher adaptativo. |
| Miau Treino | <img src="assets/icones-miau/miau-treino.webp" width="96" alt="Ícone oficial Miau Treino"> | [Fonte no commit fixo](https://github.com/claralimasilva/miau-treino/blob/d396cc0e9c3a6e393180a5ebc42aed0c09afd4dd/android/app/src/main/res/drawable-nodpi/miau_launcher_art.webp) · 192 × 192 px · Arte de foreground do launcher adaptativo e origem do ícone Web. |
| Miauboxd | <img src="assets/icones-miau/miauboxd.png" width="96" alt="Ícone oficial Miauboxd"> | [Fonte no commit fixo](https://github.com/claralimasilva/Miauboxd/blob/687f1cb116fbddfd17ab7fb29d48d4901c90b3ad/android-res/icon.png) · 1254 × 1254 px; prévia 160 × 160 px · Fonte utilizada pelo script de preparação Android; miniatura documental. |
| Miaugic | <img src="assets/icones-miau/miaugic.png" width="96" alt="Ícone oficial Miaugic"> | [Fonte no commit fixo](https://github.com/claralimasilva/miaugic/blob/d99a0c07971bfeb98b682431fe0e15acf00d2a9d/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png) · 192 × 192 px · Launcher legado (mipmap); o adaptativo usa camadas próprias. |
| Miau Paciência | <img src="assets/icones-miau/miau-paciencia.png" width="96" alt="Ícone oficial Miau Paciência"> | [Fonte no commit fixo](https://github.com/claralimasilva/miau-paciencia/blob/a8ad4b645ddefed6ab85d2794033aca7c3d6c511/src/res/drawable-nodpi/app_icon.png) · 192 × 192 px · Arte de foreground do launcher adaptativo. |
| Miauyomi | <img src="assets/icones-miau/miauyomi.png" width="96" alt="Ícone oficial Miauyomi"> | [Fonte no commit fixo](https://github.com/claralimasilva/miauyomi/blob/530f74374f58b2e30fb14b2dd4a6efb7c66ec06c/app/src/main/res/drawable-nodpi/miauyomi_launcher_art.png) · 1254 × 1254 px; prévia 160 × 160 px · Arte de foreground do launcher adaptativo; miniatura documental. |

## Como desenhar um novo ícone

- Use a identidade Miau como família visual: rosa, detalhes delicados, formas arredondadas e símbolos claros. Consulte a paleta e a tipografia do SDK para a interface; não copie um ícone existente nem suponha que todo app tenha de repetir o mesmo gatinho em uma pose igual.
- Escolha um símbolo próprio da função do app e uma silhueta reconhecível. Compare lado a lado, em tamanho de launcher pequeno, com os sete exemplos e com os apps mais semelhantes. Se ficarem confundíveis, mude o símbolo, forma ou composição antes de aprovar a identidade.
- Preserve proporção, contraste e espaço livre ao redor da arte. Teste as máscaras do launcher adaptativo Android e do PWA maskable e a apresentação nos temas claro e escuro. Evite uma borda dupla, margens exageradas e recortes do símbolo.
- Gere os recursos oficiais de acordo com a plataforma, incluindo ícone monocromático próprio para notificações Android. As imagens desta página são exclusivamente exemplos documentais; não as inclua no bundle Flutter, APK ou PWA, não as use como placeholders em produção nem substitua o launcher de outro app.
- Confirme origem e permissão de uso da arte antes de adotá-la. Não importe logos de terceiros, material externo ou dados privados sem direitos e autorização. Preserve o pacote, a assinatura e a identidade dos aplicativos existentes.

## Proveniência

As referências de menor resolução preservam os bytes da fonte. As prévias de Miauboxd e Miauyomi foram reduzidas a 160 × 160 px, mantendo proporção e transparência, apenas para esta galeria. Consulte os arquivos originais nos commits indicados acima e o [manifesto](assets/icones-miau/proveniencia.json) para conferir cada Git blob de origem, dimensão, tamanho e SHA-256 da referência.
