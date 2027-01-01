---
name: planejamento-entrega-miau
description: Checklist de requisitos complementares para planejar apps Miau, organizar batches e liberar versões. Use antes do Batch 1, ao revisar a completude de um planejamento ou antes da entrega final. Verifica identidade, UX, temas, Conta Miau, backup, atualização automática, automação útil, abertura direta de arquivos, cache e auditoria de regressões.
---

# Planejamento e entrega dos Miau Apps

## Objetivo

Evitar que funcionalidades de base sejam esquecidas no planejamento e só apareçam como pedidos avulsos durante o teste do APK. Aprendizado do Miau Carro: o aplicativo já tinha os batches funcionais planejados, mas identidade, distribuição, login, limites de backup, automação, abertura de documentos e fluidez precisaram ser discutidos depois.

Esta skill complementa o [padrão para novos apps](../../../docs/padrao-novos-apps.md), não substitui suas regras de segurança, privacidade, acessibilidade ou arquitetura. Não confunda requisito escrito com módulo do SDK já implementado.

## 1. Antes de implementar o primeiro batch

Leia o padrão de novos apps, a [UX de uso real](../ux-uso-real/SKILL.md), a [auditoria de bugs Flutter](../auditoria-bugs-flutter/SKILL.md) para apps Flutter/Dart e os guias técnicos aplicáveis. Para outros stacks, aplique os contratos comportamentais equivalentes.

No plano, explicite plataformas, dados locais/remotos, público, fluxos principais, limites, fontes, integrações e canal de distribuição. Classifique cada item abaixo em:

- **Obrigatório:** faz parte da base ou de uma funcionalidade prometida.
- **Condicional:** depende do domínio, plataforma, política de dados ou decisão da Clara; registre o gatilho.
- **Não aplicável:** explique objetivamente por quê. Não omita silenciosamente.

Para cada requisito aplicável, registre batch, componente existente do SDK (ou implementação necessária no consumidor), critério de aceite, dependência e pendência de teste físico. Se uma decisão puder ser tomada por padrão seguro e reversível, inclua-a no planejamento sem esperar que Clara se lembre de pedir. Não transforme a skill em autorização para serviços pagos, novas permissões, divulgação de dados ou mudanças de produção.

Modelo mínimo de acompanhamento:

| Requisito | Aplicabilidade | Batch ou existente | Aceite e evidência | Estado |
| --- | --- | --- | --- | --- |
| Tema Diurno/Noturno/Automático | Obrigatório em app com interface | Base visual | Preferência persiste após fechar/reabrir | Pendente |
| Abrir PDF diretamente | Condicional: app consulta documentos | Batch de documentos | Baixar/abrir o arquivo correto e reabrir offline | Pendente |
| Conta Miau | Conforme política de dados | Batch de conta | Login/retorno e visitante validados | Não iniciado ou justificativa explícita |

## 2. Requisitos gerais de base

### Identidade, UX e temas

- [ ] Ícone oficial e original do APK/instalador no padrão Miau; prepare o asset na base visual, confira máscara adaptativa, tamanhos e identidade sem copiar outro app. Use a [galeria de ícones](../../../docs/icones-miau.md) e preserve crédito “Desenvolvido por: Clara Cavalcante”.
- [ ] Aplique as skills UX e auditoria em cada batch apropriado, não apenas na revisão final. Planeje estados vazio, carregando, offline, sucesso e erro, ações claras, validação no campo, espaçamento, navegação e preservação de rascunhos.
- [ ] Ofereça **Diurno (claro), Noturno (escuro) e Automático (sistema)** nos ajustes de apps com interface. Automático acompanha a preferência do sistema; escolhas manuais devem persistir após reabrir. Reutilize o tema Miau, fontes e tokens existentes, sem alterar a identidade de apps legados. Para e-ink, aplique a adaptação monocromática da plataforma. Teste claro/escuro, alternância, 320 dp, fonte 2× e acessibilidade.

### Atualização e release

- [ ] Planeje desde o primeiro APK o identificador permanente, chave de assinatura protegida, backup privado recuperável, versionCode crescente, changelog e canal oficial. Atualizar deve instalar sobre a versão anterior, sem desinstalar nem perder dados. Não criar outra chave para contornar falha de atualização.
- [ ] Para distribuição Android direta, disponibilize um **version.json público de metadados**, por URL estável, independente de consulta anônima à API GitHub pelo celular. Pode ser feed estático em branch separada ou endpoint equivalente de custo existente; declare versão, código crescente, URL, identidade/digest/certificado conforme o contrato de atualização do app. Não exponha tokens nem código privado. Leia [Atualizações Android](../../../docs/miau-update.md).
- [ ] Cada merge elegível na main deve acionar automaticamente o pipeline oficial: fluxo de qualidade, build assinado, verificação do pacote/certificado/digest, publicação estável e atualização do feed **por último**. Se a mesma revisão já foi publicada ou a mudança é exclusivamente documentação/CI sem impacto no APK, não gere binário inútil; preserve o filtro e as verificações autorizados no [kit de CI e release](../../../docs/ci-release-kit.md). Não dispare releases manuais redundantes. Web e Android devem estar no mesmo conteúdo quando ambos forem plataformas do app.

### Conta Miau, backup e limites

- [ ] Se o app usar Conta Miau, planeje desde cedo login por Google e e-mail, botão reconhecível com ícone oficial do Google e modo visitante quando permitido. Reutilize o provedor OAuth existente, mas use cliente/redirect apropriados ao app. Valide o fluxo completo: navegador → autorização → retorno ao APK mesmo em cold start ou app em segundo plano → sessão reconhecida, sem loop; cancelamento, falha, logout e troca de conta. Fallback explícito de retorno compatível com Android, validando destino, state e PKCE. Não invente uma segunda conta ou contorne o OAuth. Apps locais sensíveis podem não ter conta; explique a escolha. Consulte [Conta Miau](../../../docs/conta-miau.md).
- [ ] Para backups com anexos, **avise antes de exportar, enviar ou pedir senha** quando o conjunto ultrapassar o limite. Calcule tamanho acumulado real ou estimativa conservadora que inclui anexos, serialização e overhead criptográfico; diferencie limites locais e remotos, mostre uso/disponível, preserve entrada e indique como reduzir. Valide de novo no stream/servidor, não dependa apenas do medidor da UI. Não truncar dados, descartar anexos silenciosamente ou sobrescrever backup válido. Teste vários arquivos individualmente válidos que excedem o total juntos, falha durante gravação e restauração íntegra. Não remova limites de segurança sem uma justificativa técnica.

### Fluidez e desempenho

- [ ] Evite reconstruir conteúdo ou consultar tudo a cada abertura, troca de aba, retorno de outro app ou atualização. Preserve estado da interface, tela/aba, filtros, rolagem e rascunhos apropriados; restaure preferências e conteúdo local sem bloquear a UI. Cacheie dados autorizados com chave por identidade/escopo/consulta, TTL e invalidação explícita; mostre conteúdo anterior somente se ainda válido/autorizado. Atualize em segundo plano apenas o que realmente mudou, deduplique requisições e mostre progresso compatível. Não manter cache de outra conta ou após revogação.
- [ ] Teste reabrir frio/quente, retornar de background, navegação repetida, mudança de conta, mudança de filtro, rede lenta e offline. Meça número de requisições/reconstruções/tempo e memória onde houver problema; não declare otimização só porque o loader desapareceu. Veja [padrões técnicos](../../../docs/padroes-tecnicos.md).

## 3. Requisitos condicionais: automatize tarefas do domínio

Pergunte no planejamento **o que uma pessoa iniciante teria de procurar, digitar, repetir ou aprender manualmente para usar o app**. Se a informação já existe numa fonte confiável ou pode ser derivada dos dados que a pessoa já forneceu, proponha automação segura e útil. Não automatize consentimentos, ações irreversíveis ou decisões clínicas/técnicas de risco.

- [ ] **Pesquisa e preenchimento inteligente:** se o app consulta catálogos, documentos ou informações externas, use dados mínimos já cadastrados (por exemplo, marca/modelo/ano/versão do carro, título e edição de uma obra). Busque fontes oficiais ou verificadas, identifique origem/edição, trate correspondência ambígua, preserve o ID canônico, preencha somente campos confirmados e permita corrigir. Não exigir pesquisas repetidas no navegador nem inventar informação para preencher lacuna. Sem APIs pagas ou scraping frágil na base sem autorização e análise de alternativas.
- [ ] **Abrir o resultado diretamente:** quando a tarefa é consultar um PDF ou arquivo, retorne o documento real, não só uma consulta de busca. Se houver URL pública/permitida confirmada, ofereça baixar e abrir no visualizador apropriado, preferencialmente a cópia local offline, com progresso, erro junto à ação e reabertura sem baixar outra vez. Valide HTTPS/origem, redirecionamentos, timeouts, tamanho e formato real; trate fonte indisponível, arquivos grandes e cancelamento sem apagar dados anteriores. Não adivinhar URLs nem redistribuir documentos sem direito. Busca externa é fallback opcional, não o resultado principal. Quando ano/edição não tiver fonte exata, avise e deixe a pessoa escolher; nunca substituir silenciosamente por outra edição.
- [ ] **Itens iniciais úteis:** para apps de acompanhamento, criar modelos editáveis e pré-seleções sensatas no contexto do cadastro inicial, com opção de excluir/recusar, evitando que a pessoa precise conhecer todo o domínio. Inclua orientações simples do propósito de cada item, sem inventar periodicidades, dosagens, parâmetros ou prescrições. Não duplicar registros em reabertura/edição; não mexer retroativamente em escolhas do usuário.

### Exemplo do Miau Carro

- A partir dos dados do veículo, sugerir manuais e fichas técnicas de fonte oficial, com ano-modelo, motor, versão e câmbio diferenciados. Se há PDF válido, baixar, abrir e manter privado; permitir importar manualmente. Não apresentar outra edição como a correta.
- Pré-cadastrar cuidados gerais editáveis (pneus, óleo, arrefecimento quando equipado, freios, luzes, painel), com contexto para quem não entende de mecânica. Intervalos e valores específicos só quando confirmados no manual correto ou informados pelo usuário; sem recomendar manutenção baseada em valores presumidos.
- Ao voltar ao app, manter a aba e o estado, atualizar só dados efetivamente alterados e respeitar notificações e sincronização sem forçar recarga inteira.

## 4. Entre batches e antes da versão oficial

- [ ] Releia a matriz de requisitos a cada batch. Verifique integrações com batches anteriores, migrações, persistência, estados vazios, falhas de rede, retorno de intents, conta, tema, anexos, backup, navegação, permissões e retomada. Não duplicar módulos já entregues, corrigir causa em vez de mascarar teste. Use a skill de auditoria e acrescente testes de regressão para bugs reais.
- [ ] Faça uma auditoria final transversal, não apenas da feature recém-construída: teste caminho inicial até o resultado, operações negativas, dados preservados, desempenho, integração e comportamento quando reabre; confira PR, HEAD, CI e assinatura. Liste o que foi realmente testado e o que ficou para aparelho físico. Uma suíte verde não prova download real, login real, notificações físicas ou sincronização entre aparelhos.
- [ ] **QA físico preferencialmente no APK oficial**, quando Clara autorizar e a alteração for segura após CI/revisão. Não exigir APK de teste separado para correções visuais rotineiras ou fluxos de baixo risco. Use preview/debug isolado quando necessário para evitar risco a dados reais, migrações, autenticação/sync sensível, assinatura, produção, ou quando explicitamente solicitado. Não publicar com CI falho, nem usar o aparelho da Clara como substituto de verificações automatizadas.
- [ ] Após autorização de mescla/publicação, acompanhar a única publicação elegível até confirmar versão/tag/SHA, asset, certificado, hash, feed e link de download; registrar no Miau Tarefas, entregar instruções de teste físico e preservar versão anterior em caso de falha. Diferenciar implementado, CI aprovado, mesclado, publicado e validado no aparelho.

## 5. Entrega do planejamento

O plano só está pronto quando contempla os requisitos de base e os condicionais pertinentes, com status e critérios verificáveis. Declare o que ficará para outro batch e por quê. Não chamar de completo um app que ainda depende de descobrir durante o uso como atualizar, entrar na conta, abrir arquivos, fazer backup ou executar as tarefas centrais.
