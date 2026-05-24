## Requisitos Funcionais

1. O sistema deve permitir introduzir uma prescrição através de texto manual, fotografia ou ficheiro PDF.
2. O sistema deve permitir extrair automaticamente medicamentos e dosagens a partir de OCR e da leitura da imagem.
3. O sistema deve permitir identificar medicamentos através da embalagem, do rótulo e do código de barras por visão computacional.
4. O sistema deve permitir pesquisar medicamentos por texto e por voz.
5. O sistema deve permitir cruzar a medicação introduzida com o perfil clínico do utilizador para detetar interações, contraindicações e duplicações.
6. O sistema deve apresentar classificações de risco e explicações em linguagem simples.
7. O sistema deve permitir consultar detalhes do medicamento a partir da base local e aceder à informação associada no Infarmed.
8. O sistema deve carregar automaticamente a base local de medicamentos e folhetos informativos no arranque da aplicação.

## Requisitos Não Funcionais

1. A aplicação deve funcionar com armazenamento local, sem exigir contas obrigatórias nem sincronização em nuvem para o uso normal.
2. A inferência de visão computacional deve ocorrer num isolado separado da interface para evitar bloqueios.
3. As funcionalidades de OCR, câmara, voz e síntese de voz devem depender apenas das permissões e capacidades do dispositivo.
4. A solução deve ser modular, separando apresentação, serviços, modelos, aquisição de dados e motor de risco.
5. A solução deve ser resiliente a dados incompletos, utilizando fallbacks quando não existir correspondência exacta.
6. A arquitectura deve permitir evolução futura do catálogo de medicamentos, do modelo de visão e das regras de correspondência.
7. O carregamento inicial da base local e dos serviços não deve bloquear permanentemente a abertura da aplicação.
8. A interface deve manter uma linguagem educativa e compreensível para utentes e cuidadores.
