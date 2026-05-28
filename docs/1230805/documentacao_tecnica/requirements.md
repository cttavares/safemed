## Requisitos Funcionais

1. O sistema deve permitir criar, editar e gerir perfis clínicos múltiplos no mesmo dispositivo, assegurando o isolamento de condições clínicas, alergias, restrições e características fisiológicas (idade, sexo, gravidez).
2. O sistema deve incorporar um módulo de seleção visual de órgãos afetados dentro do perfil do utente, para mapear patologias de forma intuitiva.
3. O sistema deve permitir a introdução de planos de prescrição detalhados, suportando tanto horários fixos de medicação como agendamentos flexíveis baseados em intervalos regulares.
4. O sistema deve emitir alertas no momento estipulado para a toma da medicação e exigir confirmação interativa do utilizador para registo da adesão.
5. O sistema deve gerar e manter um histórico detalhado de medicação, registando apenas as tomas que foram ativamente confirmadas pelo utente/cuidador.
6. O sistema deve calcular o tempo de atraso na toma da medicação; caso o atraso seja significativo (ex: > 60 minutos), deve sugerir proativamente a reprogramação da próxima dose no ecrã de edição.
7. O sistema deve integrar um motor de avaliação de risco local (motor de decisão determinístico) capaz de cruzar, em tempo real, a prescrição médica com o perfil de saúde ativo, gerando alertas imediatos para potenciais interações, contraindicações e incompatibilidades.
8. O sistema deve permitir solicitar uma Revisão Inteligente do plano médico, na qual um Modelo de Linguagem (LLM) analisa a prescrição, sugere melhorias e identifica riscos, consolidando os alertas do motor local.

## Requisitos Não Funcionais

1. A aplicação deve preservar totalmente a privacidade clínica, mantendo o isolamento dos perfis e o motor de decisão de risco (RiskEngine) a funcionar 100% offline via armazenamento local.
2. A integração com o LLM deve implementar uma arquitetura de alta disponibilidade através de um mecanismo automático de *fallback* entre provedores (Gemini como primário, Groq como secundário).
3. O código fonte da aplicação não deve conter nem expor as chaves de API dos modelos de linguagem, devendo estas ser geridas através de ficheiros de configuração excluídos do controlo de versão (`.gitignore`).
4. A comunicação HTTP com as APIs de LLM deve assegurar a codificação correta dos caracteres (UTF-8), prevenindo falhas no processamento de terminologia clínica e caracteres especiais da língua portuguesa.
5. O retorno textual fornecido pela Revisão Inteligente deve ser apresentado utilizando uma formatação estruturada em *Markdown* (com títulos, negritos e listas) e redigido num tom educativo em Português de Portugal.
6. A interface de planeamento e confirmação de tomas deve ser orientada à prevenção de falhas cognitivas por parte de idosos ou cuidadores, sinalizando atrasos com *badges* visuais intuitivos.
