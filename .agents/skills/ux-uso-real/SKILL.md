---
name: ux-uso-real
description: Cria, melhora ou revisa interfaces de aplicativos, sites, painéis e ferramentas de uso frequente com foco na experiência real, clareza, hierarquia, feedback e eficiência. Use ao criar ou modificar telas, fluxos, formulários, componentes e ações de interface; não aplique a tarefas puramente de backend sem impacto na experiência.
---

# UX de uso real

## Objetivo

Projetar para quem vai usar o produto, não para quem vai admirar uma captura de tela. Uma interface bonita pode ser cansativa, confusa ou lenta. Preserve a identidade visual escolhida pelo usuário, mas faça cada elemento ajudar a completar a tarefa.

## Antes de desenhar ou alterar

Identifique a tarefa principal da tela, quem a realiza, com que frequência e em quais condições: dispositivo pequeno, teclado, uso com uma mão, pressa, pouca conexão, distrações ou trabalho repetitivo. Observe o fluxo existente e os componentes do projeto antes de propor mudanças. Não invente problemas, métricas ou necessidades que não foram demonstrados.

Se o pedido for de revisão, aponte primeiro os problemas observáveis e suas consequências. Se for de implementação, corrija o escopo solicitado sem redesenhar o restante do aplicativo.

## Hierarquia e espaço

- Dê maior destaque visual à informação e à ação mais importantes para aquela tarefa. Use tamanho, posição, peso tipográfico, contraste e espaçamento para guiar o olhar.
- Evite listas de metadados em que nome, horário, categoria e ação aparecem na mesma linha, no mesmo peso e separados apenas por pontinhos. Organize por significado: destaque o dado que orienta a decisão e reúna ou empilhe os demais conforme a largura disponível. Separadores discretos ainda servem a metadados curtos e relacionados.
- Não transforme cada informação em um card enorme. Agrupe conteúdos relacionados, compacte controles repetidos e alinhe elementos que exercem funções semelhantes.
- Remova títulos duplicados, saudações genéricas, subtítulos de preenchimento, badges decorativos, indicadores redundantes e blocos que ocupam espaço sem ajudar. Mantenha-os quando realmente fizerem parte da função ou da identidade desejada.
- Não coloque todos os botões com o mesmo destaque: ação principal visível, ações secundárias discretas e opções menos usadas em menu, gaveta ou expansão contextual. Não esconda ações frequentes só para parecer minimalista.
- Preserve os dados úteis acima da dobra quando possível, sem comprimir texto ou reduzir áreas de toque. Em telas pequenas, escolha a densidade pelo conteúdo e não por uma grade arbitrária.

## Cor e identidade

Use as cores do tema para identidade, navegação e ações. Reserve **destaques fortes de estado** para algo que exija atenção: erro, risco, seleção, conflito, pendência ou resultado relevante. Se tudo tem cor, brilho, borda e badge, nada se destaca.

Um estado normal pode ser neutro; sucesso pode ter confirmação discreta. Use rótulos e ícones junto à cor quando o significado for importante. Nunca dependa apenas de vermelho/verde para comunicar estado. Não troque a estética, as fontes ou os componentes do projeto sem necessidade.

Exemplo: um painel pode usar rosa/lilás como identidade, valores neutros e legíveis, um único botão principal em destaque e vermelho apenas para o caixa com problema. Não precisa de um gradiente em cada cartão nem de uma bolinha verde dizendo que tudo está normal.

## Legibilidade, fontes e componentes

- Evite fundos e gradientes que façam o texto desaparecer. Verifique contraste de pelo menos 4,5:1 para texto comum; em um gradiente, confira também o trecho de menor contraste, não só a cor média. Teste os temas e estados do componente. Prefira uma cor sólida quando o gradiente não acrescenta nada.
- Escolha tipografia de acordo com a função e a identidade do produto, não por padrão de IA. Use fontes de leitura para textos e menus; considere uma fonte monoespaçada ou números tabulares quando alinhar valores, códigos ou tempos for útil. O zero pontuado é útil para distinguir caracteres em códigos, mas não precisa dominar a interface.
- Use um conjunto consistente de ícones reconhecíveis, com rótulos ou nomes acessíveis. Evite emoji como substituto de ícone semântico de navegação, exclusão, busca ou segurança: aparência e leitura variam entre sistemas. Emojis e mascotes são bem-vindos como expressão estética ou feedback, sem serem a única pista sobre uma ação.
- Badges de novidade devem corresponder a algo realmente novo e desaparecer conforme prazo ou interação. Indicadores de estado precisam refletir o estado real; não mantenha vários pontos piscando para dizer que tudo funciona. Priorize o aviso que pede ação.

## Fluidez para tarefas frequentes

- Minimize passos, confirmações desnecessárias, cliques repetidos e trocas de tela. Para tarefas repetitivas em desktop, preserve foco, navegação por teclado e atalhos úteis; no celular, priorize toque e gestos previsíveis.
- Use controles próximos aos valores que alteram. Preserve seleção, filtros, posição de rolagem e contexto após uma ação, salvo quando a tarefa realmente exige navegar.
- Não recarregue toda a tela, recrie imagens ou resete a lista a cada atualização. Mantenha o conteúdo disponível até o próximo estar pronto; evite flashes, saltos e animações que bloqueiem a interação.
- Use animação breve e opcional quando ela comunicar mudança de estado ou orientação. Nunca sacrifique rapidez ou legibilidade por espetáculo.
- Ofereça desfazer ou confirmação proporcional nas ações destrutivas; não confunda tarefas comuns com operações irreversíveis.

## Retorno de cada ação e estados reais

Toda ação significativa deve deixar claro: o pedido foi recebido, está em execução, terminou ou falhou. O retorno pode ser a própria mudança visual se for inequívoca; uma notificação curta ajuda quando a mudança não é evidente.

- Enquanto salva ou envia, mostre progresso pertinente e impeça duplo clique de repetir a operação. Não deixe o botão parecer morto, nem use apenas um indicador genérico sem contexto.
- Confirme sucesso **depois** de a operação correspondente ser concluída. Diferencie salvo localmente de sincronizado na nuvem; não diga que algo foi salvo/removido quando não foi.
- Em falha, diga o que aconteceu em linguagem simples, o que foi preservado e qual ação resolve, quando houver. Preserve entrada, seleção e alterações locais. Não obrigue a pessoa a preencher tudo de novo.
- Em uso offline, mostre o que continua funcionando e o que está pendente. Quando existir uma fila persistente real, informe que o dado foi salvo no aparelho e será enviado quando possível. Não prometa fila, retry ou recuperação se o app não implementa esse comportamento.
- Trate espera, vazio, indisponibilidade e estado concluído como estados da interface. Evite mostrar erro onde apenas não há dados; não use dados fictícios como se fossem reais.
- Se usar skeletons, faça-os ocupar o mesmo espaço e ter formas coerentes com o conteúdo final. Evite que cards, rodapés e botões mudem de posição quando chegam dados: além da sensação de instabilidade, a pessoa pode clicar na ação errada.

## Texto que ajuda a agir

Prefira rótulos claros e curtos que nomeiem a ação e, quando necessário, seu objeto: “Salvar ficha”, “Agendar banho”, “Excluir cliente” ou “Enviar backup”, em vez de “Confirmar”, “Enviar” e “Continuar” sem contexto. Se uma tela precisa de uma explicação longa para cada controle comum, revise a estrutura ou os nomes antes de adicionar mais texto.

Mantenha explicações quando protegem dados, esclarecem consequências, orientam uma decisão complexa ou garantem acessibilidade. Detalhes opcionais podem ficar em ajuda contextual, tooltip, expansão ou link. Não substitua informação essencial por um ícone ambíguo.

## Conta e segurança não se resolvem apenas com UI

Ao revisar autenticação e gestão de conta, avalie se os métodos existentes, a recuperação de acesso, as sessões e a verificação em duas etapas atendem ao risco real do produto. Identifique lacunas, como login apenas por senha sem proteção adicional em uma conta sensível. Se o projeto já disponibiliza autenticação adicional, ofereça configuração clara e fluxos completos de código, recuperação, erro e retorno.

Não simule um recurso de segurança com um botão sem backend, nem altere autenticação, permissões ou política de dados fora do escopo aprovado. A ausência de erros visuais não comprova segurança. Diferencie melhorias de interface de lacunas funcionais que exigem implementação e testes próprios.

## Verificação antes de entregar

Percorra o fluxo como uma pessoa usando o produto, não apenas como uma captura bonita:

1. A tarefa principal aparece de imediato e é possível concluí-la sem passos desnecessários?
2. A interface continua compreensível com os elementos secundários ocultos? Há espaço suficiente para conteúdo e controles?
3. As ações dão retorno inequívoco durante execução, sucesso, erro e, quando pertinente, ausência de conexão? Cliques repetidos não duplicam a operação?
4. Filtros, seleção, dados, posição e preferências importantes continuam após navegar e retornar?
5. A tela funciona no tamanho real dos dispositivos-alvo, nos temas existentes, com contraste verificado, texto ampliado, ícones acessíveis e sem depender apenas de cor? No desktop, foco e teclado são utilizáveis?
6. O estado visual representa o estado real do sistema? Não há regressão de função, acessibilidade ou persistência?

Teste os fluxos relevantes com dados sintéticos e recursos já disponíveis. Em tarefas de implementação, relate os testes realmente executados e o que ficou sem validação física. Não declare sucesso visual apenas porque o código compila. Se uma verificação falhar, investigue dentro dos limites estabelecidos pela pessoa; não crie serviços pagos, publique, altere produção ou acumule tentativas sem autorização.

## Aplicação à estética Miau

Quando a tarefa envolver os Miau Apps, mantenha a paleta rosa/lilás/ameixa, Quicksand/Nunito quando já adotadas, os mascotes e componentes existentes. Use os gatinhos com propósito (celebração, estado vazio, feedback), sem lotar a tela. Prefira gavetas para opções secundárias, controles alinhados que não desperdicem espaço, menus compactos e estados de ação claros. Remoções devem acompanhar o padrão de risco do projeto. A estética complementa a tarefa, sem tirar o foco do leitor, treino, partida ou carta.

## Entrega

Em revisão, indique os achados prioritários e a correção concreta: onde está, qual problema causa e como simplificar. Em implementação, aplique mudanças focalizadas no sistema visual existente e descreva o que mudou, quais fluxos foram validados e o que ainda precisa ser testado.
