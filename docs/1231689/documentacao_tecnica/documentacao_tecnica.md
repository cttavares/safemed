# Documentação Técnica

## 1. Enquadramento

O SafeMed é uma aplicação Flutter para apoio ao utente na gestão segura de medicamentos, combinando navegação clínica, criação de planos de prescrição, exploração de medicamentos e análise de conteúdos provenientes de fontes locais e externas.

O repositório está organizado em três blocos principais:

- a aplicação Flutter, responsável pela experiência do utilizador e pela orquestração dos serviços;
- a pipeline de webscraping, responsável por recolher dados do Infarmed e gerar a base SQLite embebida na app;
- a pipeline de visão computacional, responsável por treinar o modelo YOLO e exportá-lo para TFLite.

## 2. Visão Geral da Arquitetura

Na aplicação Flutter, o arranque acontece em [lib/main.dart](../../../lib/main.dart), onde são carregados os stores locais, os serviços Infarmed e a agenda de alarmes. O ecrã inicial em [lib/screens/home_screen.dart](../../../lib/screens/home_screen.dart) encaminha o utilizador para os principais módulos.

O subsistema mais relevante para esta documentação é o Medication Explorer, implementado em:

- [lib/screens/medication_explorer/medication_explorer_screen.dart](../../../lib/screens/medication_explorer/medication_explorer_screen.dart)
- [lib/screens/medication_explorer/medication_explorer_camera_controller.dart](../../../lib/screens/medication_explorer/medication_explorer_camera_controller.dart)
- [lib/screens/medication_explorer/medication_match_engine.dart](../../../lib/screens/medication_explorer/medication_match_engine.dart)
- [lib/services/medication_explorer_service.dart](../../../lib/services/medication_explorer_service.dart)

Esse fluxo combina três entradas de pesquisa:

- visão computacional em tempo real;
- OCR sobre fotografia;
- pesquisa manual por texto ou voz.

Os resultados são cruzados com a base local de medicamentos em [lib/services/infarmed_related_services/drug_regist_service.dart](../../../lib/services/infarmed_related_services/drug_regist_service.dart) e com os folhetos informativos em [lib/services/infarmed_related_services/informative_bill_service.dart](../../../lib/services/infarmed_related_services/informative_bill_service.dart).

## 3. Pipeline de Dados

1. O webscraping em `drug_info_webscraping/acquire_drugs/` recolhe a informação do Infarmed e produz registos estruturados.
2. O exportador `sqlite_prepopulation_export_method.py` consolida os dados e copia a base para `assets/meds_infarmed.sqlite`.
3. No arranque da app, os serviços `DrugRegistService` e `InformativeBillService` carregam a base SQLite para memória.
4. O explorer consulta essa memória em cada pesquisa e acrescenta contexto clínico quando existe correspondência.
5. A pipeline `med_recognition_train/` treina o YOLO e exporta o modelo para `assets/yolo11s/tflite/med_recog_best_int8.tflite` e `labels.txt`.
6. O controlador de câmara usa esses assets através de um isolado dedicado para processar frames em tempo real.

## 4. Componentes Principais

- Apresentação: home, perfis, administração, alertas, prescrições, settings e explorer.
- Serviços de domínio: parser de prescrição, risco, stores locais, explorador de medicamentos, OCR e scheduler de alarmes.
- Dados: modelos `DrugRegist`, `InformativeBill`, `MedicationMatch`, `PrescriptionPlan`, `Profile` e `MedicationHistory`.
- Aquisição de dados: Playwright, exportação SQLite e extração de folhetos informativos.
- Visão computacional: Flutter Vision, camera, isolados e inferência YOLO.

## 5. Diagramas

- [Diagrama de casos de uso](use_case_diagram.puml)
- [Diagrama de componentes](component_diagram.puml)
- [Diagrama de classes do subsistema de exploração](class_diagram_medication_explorer.puml)

## 6. Observações Técnicas

- O carregamento da base local foi desenhado para falhar de forma segura, mantendo a app utilizável mesmo sem dados completos.
- A visão computacional está limitada ao Android no estado atual do código.
- O explorer agrega resultados com prioridade manual, OCR e visão, removendo duplicados por nome do medicamento.
- A navegação para o Infarmed é feita apenas quando existe URL válida associada ao registo.
