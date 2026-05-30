# Documentação Técnica: Gestão Clínica e Segurança

## 1. Enquadramento

O módulo central de gestão clínica do SafeMed foca-se em quatro pilares fundamentais: a gestão estruturada de múltiplos perfis no mesmo dispositivo, o planeamento e rastreio avançado de tomas de medicação, a análise inteligente de prescrições com recurso a Modelos de Linguagem de Larga Escala (LLM), e um motor de decisão local para avaliação de risco clínico em tempo real.

O objetivo desta componente é assegurar que cada utente dispõe de um ambiente seguro, isolando as suas condições clínicas, prevenindo ativamente erros de medicação (como interações ou contraindicações) e promovendo ativamente a adesão terapêutica através de fluxos de confirmação.

## 2. Visão Geral da Arquitetura

Este subsistema cruza várias camadas da aplicação Flutter e interage fortemente com o estado local:

- **Gestão de Perfis (`ProfileStore`, `Profile`):** Garante o isolamento de dados de múltiplos utilizadores. Cada perfil armazena atributos clínicos vitais: alergias, patologias, restrições médicas, gravidez e seleção visual de órgãos afetados.
- **Planeamento e Histórico (`PlanStore`, `MedicationHistoryStore`):** Orquestra os planos de medicação ativos e regista o histórico real de tomas através da confirmação interativa gerada pelos alarmes.
- **Análise Inteligente (`LlmReviewService`):** Integra com a API da Groq (Llama 3.3 70B) ou Gemini para analisar prescrições à luz do perfil clínico do utilizador, sugerindo melhorias e identificando riscos num formato estruturado em Markdown.
- **Motor de Risco Local (`RiskEngine`):** Processamento offline e em tempo real que aplica regras determinísticas de segurança clínica (limitações de idade, gravidez, alergias e contraindicações), cruzando o plano farmacológico com o perfil de saúde atual.

## 3. Fluxo de Dados e Decisão

1. **Registo de Perfil:** O utilizador regista os seus dados (ou de familiares), definindo patologias e alergias. Os dados são armazenados localmente e criptografados (quando aplicável).
2. **Criação do Plano:** Na submissão de um plano de medicação, o sistema permite estipular horários fixos ou esquemas baseados em intervalos regulares.
3. **Avaliação de Risco Contínua:** Antes e durante a toma, o `RiskEngine` avalia a medicação contra o perfil selecionado e emite alertas determinísticos preventivos (ex: *Contraindicado na Gravidez*, *Alerta de Alergia*).
4. **Revisão Inteligente:** A pedido do utilizador, o LLM recebe o perfil, o plano e os alertas do motor de risco. O modelo devolve uma segunda opinião clínica formatada, suportando a tomada de decisão.
5. **Rastreio de Tomas e Adesão:** No horário estipulado, o sistema notifica o utente. Se a toma for confirmada ("Taken"), a entrada é guardada no `MedicationHistoryStore`. Caso ocorra um atraso significativo (ex: > 60 min), a aplicação interage ativamente, sugerindo a reprogramação da dose seguinte para evitar o encavalitamento de tomas.

## 4. Componentes Principais

- **Serviços de Domínio:** `ProfileStore`, `PlanStore`, `AlertStore`, `MedicationHistoryStore`, `LlmReviewService`, `RiskEngine`.
- **Modelos:** `Profile` (isolamento de condições e órgãos afetados), `PrescriptionPlan` (estrutura do plano ativo), `PlanMedication` (esquemas posológicos), `MedicationHistory` (registo consolidado de adesão).
- **Apresentação:** Ecrãs de criação de perfil, formulário de prescrição (`PlanFormScreen`), detalhe do plano (`PlanDetailScreen` com integração do bottom sheet de Inteligência Artificial), ecrã de alertas com badges de controlo de atraso (`AlertsScreen`) e visualização do histórico.

## 5. Diagramas

**Geral:**
- [Visão Geral da Solução](c4+1/general/puml/visao_geral_solucao.puml)
- [Diagrama de Domínio](c4+1/general/puml/diagrama_dominio.puml)

**Nível 1 (Contexto e Cenários):**
- [Diagrama de Contexto (Nível 1)](c4+1/lvl1/puml/nivel1_contexto.puml)
- [Casos de Uso / Cenários (Nível 1)](c4+1/lvl1/puml/nivel1_cenarios.puml)
- [Processos Globais (Nível 1)](c4+1/lvl1/puml/nivel1_processos.puml)

**Nível 2 (Lógico, Físico e Processos):**
- [Diagrama Lógico (Nível 2)](c4+1/lvl2/puml/nivel2_logico.puml)
- [Diagrama Físico (Nível 2)](c4+1/lvl2/puml/nivel2_fisico.puml)
- [Processo de Gestão e Avaliação (Nível 2)](c4+1/lvl2/puml/nivel2_processos_gestao.puml)

**Nível 3 (Componentes) e +1 (Classes):**
- [Diagrama de Componentes (Nível 3)](c4+1/lvl3/puml/nivel3_componentes.puml)
- [Diagrama de Componentes Detalhado (+1)](c4+1/+1/puml/component_diagram.puml)
- [Diagrama de Classes (+1)](c4+1/+1/puml/class_diagram_clinical_management.puml)

## 6. Observações Técnicas

- **Segurança e Privacidade:** A gestão das chaves do LLM foi desenhada para nunca expor dados no código fonte público (`secrets.dart` gitignored). A persistência de perfis e planos funciona 100% offline, garantindo privacidade absoluta dos dados médicos.
- **Resiliência do LLM:** Foi implementado um sistema de *fallback* automático (Gemini como primário, Groq como secundário) que lida ativamente com limites de quota de API e falhas de rede.
- **Formatação de Dados:** Para suportar os modelos de linguagem em Português de Portugal, o cliente HTTP (`dart:io`) injeta explicitamente codificação UTF-8 (`utf8.encode()`), evitando a corrupção de caracteres especiais nas *prompts*.
- **Desacoplamento do Motor de Risco:** O `RiskEngine` funciona de forma totalmente síncrona e determinística, sem depender do sucesso do LLM ou da ligação à internet.
