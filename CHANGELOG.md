# Changelog

## Não publicado

- Novo pacote `packages/miau_core` (0.1.0), em Dart puro: mesclagem de três vias, regras de cache e casos de teste em JSON para Dart e Kotlin. O `miau_sdk` não muda de API nem de comportamento.
- Novo guia de [padrões técnicos](docs/padroes-tecnicos.md), com os erros que cada regra evita e o equivalente em Kotlin.
- `miau_core`: documentação de `lastSent` corrigida. É o que o aparelho tinha ao enviar, não o resultado mesclado. O código não mudou.

## 0.2.0

- Conta Miau opcional, ligada aos adaptadores do app para login, cadastro, confirmação e recuperação.
- Fluxo versionado para termos de uso e ciência do aviso de privacidade, com armazenamento fornecido pelo app.
- Checagem de atualizações por canal, sem instalar APKs nem executar tarefas no import.
- A API de tema e welcome do SDK 0.1 continua disponível. Nenhum app existente foi migrado nesta versão do código.

## 0.1.0

- Paletas Miau, Nunito e Quicksand, welcome adaptável e verificações reutilizáveis para Flutter.
