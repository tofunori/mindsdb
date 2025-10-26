-- ============================================================================
-- REQUÊTES SQL PRÊTES À L'EMPLOI - RAG AVEC ARTICLES SCIENTIFIQUES ET CLAUDE
-- ============================================================================
-- Copiez-collez ces requêtes dans l'interface MindsDB SQL Editor
-- Remplacez les valeurs entre <> par vos propres valeurs

-- ============================================================================
-- SECTION 1 : CONFIGURATION INITIALE
-- ============================================================================

-- 1.1 Créer l'engine Anthropic pour Claude
CREATE ML_ENGINE anthropic_engine
FROM anthropic
USING
    anthropic_api_key = '<votre-clé-anthropic>';


-- 1.2 Créer la Knowledge Base avec OpenAI (Option recommandée)
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    embedding_model = {
        "provider": "openai",
        "model_name": "text-embedding-3-large",
        "api_key": "<votre-clé-openai>"
    },
    reranking_model = {
        "provider": "openai",
        "model_name": "gpt-4o",
        "api_key": "<votre-clé-openai>"
    },
    content_columns = ['content'],
    id_column = 'doc_id',
    metadata_columns = ['title', 'authors', 'year', 'journal', 'keywords'];


-- 1.3 Alternative : Knowledge Base avec Azure OpenAI
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    embedding_model = {
        "provider": "azure_openai",
        "model_name": "text-embedding-3-large",
        "api_key": "<votre-clé-azure>",
        "base_url": "https://<votre-instance>.openai.azure.com/",
        "api_version": "2024-02-01"
    },
    reranking_model = {
        "provider": "azure_openai",
        "model_name": "gpt-4o",
        "api_key": "<votre-clé-azure>",
        "base_url": "https://<votre-instance>.openai.azure.com/",
        "api_version": "2024-02-01"
    },
    content_columns = ['content'],
    id_column = 'doc_id',
    metadata_columns = ['title', 'authors', 'year', 'journal'];


-- 1.4 Alternative : Knowledge Base avec Ollama (Local, Gratuit)
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    embedding_model = {
        "provider": "ollama",
        "model_name": "nomic-embed-text",
        "base_url": "http://localhost:11434"
    },
    reranking_model = false,
    content_columns = ['content'],
    id_column = 'doc_id',
    metadata_columns = ['title', 'authors', 'year', 'journal'];


-- ============================================================================
-- SECTION 2 : INSERTION DE DONNÉES
-- ============================================================================

-- 2.1 Insérer depuis un fichier uploadé (après upload via GUI)
INSERT INTO scientific_papers_kb (content, title, authors, year, journal, keywords, doc_id)
SELECT
    content,
    title,
    authors,
    year,
    journal,
    keywords,
    HASH(content) as doc_id
FROM files.<nom_de_votre_fichier>;


-- 2.2 Insertion manuelle d'un article de test
INSERT INTO scientific_papers_kb (content, title, authors, year, journal, keywords)
VALUES (
    'Deep learning has revolutionized medical image analysis. CNNs have shown remarkable performance...',
    'Deep Learning for Medical Image Analysis',
    'Smith, J., Johnson, M.',
    2023,
    'IEEE Transactions on Medical Imaging',
    'deep learning, medical imaging, CNN'
);


-- 2.3 Insertion en batch depuis une base de données
-- (D'abord connecter votre base de données)
CREATE DATABASE papers_db
WITH ENGINE = 'postgres',
PARAMETERS = {
    "host": "<host>",
    "port": 5432,
    "database": "<database>",
    "user": "<user>",
    "password": "<password>"
};

-- Puis insérer
INSERT INTO scientific_papers_kb (content, title, authors, year, journal, doc_id)
SELECT
    paper_content as content,
    paper_title as title,
    paper_authors as authors,
    publication_year as year,
    journal_name as journal,
    paper_id as doc_id
FROM papers_db.scientific_articles
WHERE publication_year >= 2020;


-- ============================================================================
-- SECTION 3 : CRÉATION DU MODÈLE CLAUDE ET DE L'AGENT
-- ============================================================================

-- 3.1 Créer le modèle Claude conversationnel
CREATE MODEL claude_scientific_assistant
PREDICT answer
USING
    engine = 'langchain',
    anthropic_api_key = '<votre-clé-anthropic>',
    model_name = 'claude-3-sonnet-20240229',  -- ou claude-3-opus-20240229
    mode = 'conversational',
    user_column = 'question',
    assistant_column = 'answer',
    max_tokens = 2000,
    temperature = 0.3,
    verbose = True,
    prompt_template = 'You are a scientific research assistant specialized in analyzing academic papers. Provide detailed, accurate answers based on the provided context. Always cite specific papers when making claims and use scientific terminology appropriately.';


-- 3.2 Créer le skill de retrieval
CREATE SKILL scientific_papers_skill
USING
    type = 'knowledge_base',
    source = 'scientific_papers_kb',
    description = 'Scientific research papers database containing articles about AI, machine learning, medical imaging, NLP, and related topics';


-- 3.3 Créer l'agent
CREATE AGENT research_assistant
USING
    model = 'claude_scientific_assistant',
    skills = ['scientific_papers_skill'],
    max_iterations = 5;


-- ============================================================================
-- SECTION 4 : REQUÊTES DE RECHERCHE DANS LA KNOWLEDGE BASE
-- ============================================================================

-- 4.1 Recherche sémantique simple
SELECT
    chunk_content,
    metadata->>'title' as title,
    metadata->>'authors' as authors,
    metadata->>'year' as year,
    distance
FROM scientific_papers_kb
WHERE search_query = 'transformer architectures in natural language processing'
ORDER BY distance ASC
LIMIT 5;


-- 4.2 Recherche avec filtre par année
SELECT
    chunk_content,
    metadata->>'title' as title,
    metadata->>'authors' as authors,
    metadata->>'year' as year,
    distance
FROM scientific_papers_kb
WHERE search_query = 'deep learning medical imaging'
    AND metadata->>'year' >= '2023'
ORDER BY distance ASC
LIMIT 10;


-- 4.3 Recherche avec filtre par journal
SELECT
    chunk_content,
    metadata->>'title' as title,
    metadata->>'journal' as journal,
    distance
FROM scientific_papers_kb
WHERE search_query = 'convolutional neural networks'
    AND metadata->>'journal' LIKE '%Nature%'
ORDER BY distance ASC;


-- 4.4 Recherche par auteur
SELECT DISTINCT
    metadata->>'title' as title,
    metadata->>'authors' as authors,
    metadata->>'year' as year,
    metadata->>'journal' as journal
FROM scientific_papers_kb
WHERE metadata->>'authors' LIKE '%Smith%'
ORDER BY metadata->>'year' DESC;


-- 4.5 Recherche avec multiples conditions
SELECT
    chunk_content,
    metadata->>'title' as title,
    metadata->>'keywords' as keywords,
    distance
FROM scientific_papers_kb
WHERE search_query = 'attention mechanisms vision transformers'
    AND metadata->>'year' >= '2022'
    AND metadata->>'keywords' LIKE '%transformer%'
ORDER BY distance ASC
LIMIT 15;


-- ============================================================================
-- SECTION 5 : QUESTIONS À L'AGENT CLAUDE
-- ============================================================================

-- 5.1 Question factuelle simple
SELECT answer
FROM research_assistant
WHERE question = 'What are the main deep learning architectures used in medical image segmentation?';


-- 5.2 Demande de synthèse
SELECT answer
FROM research_assistant
WHERE question = 'Summarize the key findings about transformer models in biomedical NLP based on the papers in the database.';


-- 5.3 Analyse comparative
SELECT answer
FROM research_assistant
WHERE question = 'Compare ResNet, EfficientNet, and Vision Transformers for medical image classification. Include performance metrics, computational requirements, and use cases for each.';


-- 5.4 Extraction d'information structurée
SELECT answer
FROM research_assistant
WHERE question = 'List all publicly available medical imaging datasets mentioned in the papers. For each, provide: name, size, modality, disease type, and availability link if mentioned.';


-- 5.5 Question avec contexte temporel
SELECT answer
FROM research_assistant
WHERE question = 'What are the emerging trends in AI for drug discovery according to papers published in 2023-2024?';


-- 5.6 Demande de revue de littérature
SELECT answer
FROM research_assistant
WHERE question = 'Conduct a systematic review of papers discussing GANs in medical image synthesis. For each paper, extract: 1) Main contribution, 2) GAN architecture used, 3) Dataset, 4) Performance metrics, 5) Limitations.';


-- 5.7 Question méthodologique
SELECT answer
FROM research_assistant
WHERE question = 'What are the main challenges and proposed solutions for few-shot learning in medical imaging according to recent research?';


-- 5.8 Demande de citations
SELECT answer
FROM research_assistant
WHERE question = 'Explain the concept of self-supervised learning in computer vision and cite specific papers that introduced key techniques.';


-- ============================================================================
-- SECTION 6 : ANALYSES STATISTIQUES SUR LA KNOWLEDGE BASE
-- ============================================================================

-- 6.1 Compter les documents et chunks
SELECT
    COUNT(DISTINCT _original_doc_id) as total_documents,
    COUNT(*) as total_chunks,
    COUNT(*) / COUNT(DISTINCT _original_doc_id) as avg_chunks_per_doc
FROM scientific_papers_kb;


-- 6.2 Distribution des papers par année
SELECT
    metadata->>'year' as year,
    COUNT(DISTINCT _original_doc_id) as num_papers
FROM scientific_papers_kb
GROUP BY metadata->>'year'
ORDER BY year DESC;


-- 6.3 Distribution par journal
SELECT
    metadata->>'journal' as journal,
    COUNT(DISTINCT _original_doc_id) as num_papers
FROM scientific_papers_kb
GROUP BY metadata->>'journal'
ORDER BY num_papers DESC
LIMIT 10;


-- 6.4 Auteurs les plus prolifiques
SELECT
    metadata->>'authors' as authors,
    COUNT(DISTINCT _original_doc_id) as num_papers
FROM scientific_papers_kb
GROUP BY metadata->>'authors'
ORDER BY num_papers DESC
LIMIT 20;


-- 6.5 Mots-clés les plus fréquents
SELECT
    metadata->>'keywords' as keywords,
    COUNT(*) as frequency
FROM scientific_papers_kb
WHERE metadata->>'keywords' IS NOT NULL
GROUP BY metadata->>'keywords'
ORDER BY frequency DESC
LIMIT 30;


-- 6.6 Papers récents (derniers 6 mois)
SELECT
    metadata->>'title' as title,
    metadata->>'authors' as authors,
    metadata->>'year' as year,
    metadata->>'journal' as journal
FROM scientific_papers_kb
WHERE metadata->>'year' >= '2024'
GROUP BY
    metadata->>'title',
    metadata->>'authors',
    metadata->>'year',
    metadata->>'journal'
ORDER BY metadata->>'year' DESC;


-- ============================================================================
-- SECTION 7 : GESTION DE LA KNOWLEDGE BASE
-- ============================================================================

-- 7.1 Voir le status de la knowledge base
DESCRIBE KNOWLEDGE_BASE scientific_papers_kb;


-- 7.2 Lister toutes les knowledge bases
SHOW KNOWLEDGE_BASES;


-- 7.3 Voir les premières entrées
SELECT * FROM scientific_papers_kb LIMIT 10;


-- 7.4 Supprimer un document spécifique
DELETE FROM scientific_papers_kb
WHERE _original_doc_id = '<document-id>';


-- 7.5 Supprimer tous les documents d'un auteur
DELETE FROM scientific_papers_kb
WHERE metadata->>'authors' LIKE '%<nom-auteur>%';


-- 7.6 Supprimer les documents d'une année spécifique
DELETE FROM scientific_papers_kb
WHERE metadata->>'year' = '2020';


-- 7.7 Supprimer toute la knowledge base
DROP KNOWLEDGE_BASE scientific_papers_kb;


-- ============================================================================
-- SECTION 8 : GESTION DES AGENTS
-- ============================================================================

-- 8.1 Lister tous les agents
SHOW AGENTS;


-- 8.2 Décrire un agent spécifique
DESCRIBE AGENT research_assistant;


-- 8.3 Supprimer un agent
DROP AGENT research_assistant;


-- 8.4 Lister tous les skills
SHOW SKILLS;


-- 8.5 Supprimer un skill
DROP SKILL scientific_papers_skill;


-- 8.6 Lister tous les modèles
SHOW MODELS;


-- 8.7 Supprimer un modèle
DROP MODEL claude_scientific_assistant;


-- ============================================================================
-- SECTION 9 : REQUÊTES AVANCÉES AVEC RERANKING
-- ============================================================================

-- 9.1 Recherche avec score de relevance (après reranking)
SELECT
    chunk_content,
    metadata->>'title' as title,
    relevance_score,  -- Score après reranking
    distance         -- Distance vectorielle originale
FROM scientific_papers_kb
WHERE search_query = 'attention mechanisms in vision transformers'
ORDER BY relevance_score DESC
LIMIT 10;


-- 9.2 Analyser la distribution des scores de relevance
SELECT
    metadata->>'title' as title,
    AVG(relevance_score) as avg_relevance,
    COUNT(*) as num_chunks,
    MAX(relevance_score) as max_relevance
FROM scientific_papers_kb
WHERE search_query = 'deep learning healthcare'
GROUP BY metadata->>'title'
ORDER BY avg_relevance DESC
LIMIT 10;


-- ============================================================================
-- SECTION 10 : CONFIGURATION D'UN CHATBOT (OPTIONNEL)
-- ============================================================================

-- 10.1 Connecter Slack
CREATE DATABASE my_slack
WITH ENGINE = 'slack',
PARAMETERS = {
    "token": "<xoxb-votre-slack-token>"
};


-- 10.2 Créer le chatbot
CREATE CHATBOT scientific_papers_chatbot
USING
    database = 'my_slack',
    agent = 'research_assistant',
    is_running = true;


-- 10.3 Lister les chatbots
SELECT * FROM chatbots;


-- 10.4 Supprimer le chatbot
DROP CHATBOT scientific_papers_chatbot;


-- ============================================================================
-- SECTION 11 : EXEMPLES DE QUESTIONS COMPLEXES
-- ============================================================================

-- 11.1 Revue systématique de littérature
SELECT answer
FROM research_assistant
WHERE question = 'Perform a systematic literature review on the use of deep learning in diabetic retinopathy detection. For each relevant paper, extract:
1. Study design and dataset characteristics
2. Deep learning architecture used
3. Performance metrics (sensitivity, specificity, AUC)
4. Key findings and limitations
5. Clinical implications
Present the results in a structured format.';


-- 11.2 Analyse de tendances temporelles
SELECT answer
FROM research_assistant
WHERE question = 'Analyze the evolution of attention mechanisms in computer vision from 2020 to 2024. Identify:
- Key milestones and breakthrough papers
- Shift from CNN-based to Transformer-based approaches
- Performance improvements over time
- Current state-of-the-art
Provide a chronological timeline with citations.';


-- 11.3 Comparaison méthodologique détaillée
SELECT answer
FROM research_assistant
WHERE question = 'Create a comprehensive comparison table of different approaches to medical image segmentation discussed in the papers. Include:
- Method category (U-Net variants, Transformers, etc.)
- Architecture details
- Training strategies
- Performance on common benchmarks
- Computational requirements
- Pros and cons of each approach
Format as a markdown table.';


-- 11.4 Extraction de protocoles expérimentaux
SELECT answer
FROM research_assistant
WHERE question = 'Extract and summarize the data preprocessing and augmentation techniques used across all medical imaging papers. Include:
- Normalization methods
- Augmentation strategies
- Image resolution handling
- Class imbalance solutions
Group by imaging modality (CT, MRI, X-ray, etc.).';


-- 11.5 Analyse d'impact et citations
SELECT answer
FROM research_assistant
WHERE question = 'Identify the most influential papers in the database based on how frequently they are referenced or built upon by other papers. For each influential paper, explain:
- Core contribution
- Why it is foundational
- How subsequent work has extended it
- Current relevance';


-- ============================================================================
-- SECTION 12 : MAINTENANCE ET MONITORING
-- ============================================================================

-- 12.1 Vérifier les insertions récentes
SELECT
    COUNT(*) as recent_inserts,
    MIN(_created_at) as earliest,
    MAX(_created_at) as latest
FROM scientific_papers_kb
WHERE _created_at >= NOW() - INTERVAL '7 days';


-- 12.2 Identifier les documents sans métadonnées complètes
SELECT
    _original_doc_id,
    metadata->>'title' as title,
    CASE
        WHEN metadata->>'authors' IS NULL THEN 'Missing authors'
        WHEN metadata->>'year' IS NULL THEN 'Missing year'
        WHEN metadata->>'journal' IS NULL THEN 'Missing journal'
        ELSE 'Complete'
    END as metadata_status
FROM scientific_papers_kb
WHERE
    metadata->>'authors' IS NULL OR
    metadata->>'year' IS NULL OR
    metadata->>'journal' IS NULL
LIMIT 50;


-- 12.3 Analyser la qualité des embeddings (par distance moyenne)
SELECT
    metadata->>'title' as title,
    AVG(distance) as avg_distance,
    MIN(distance) as min_distance,
    MAX(distance) as max_distance
FROM scientific_papers_kb
WHERE search_query = 'machine learning'
GROUP BY metadata->>'title'
ORDER BY avg_distance ASC
LIMIT 20;


-- ============================================================================
-- SECTION 13 : EXPORT ET BACKUP
-- ============================================================================

-- 13.1 Exporter les métadonnées de tous les documents
SELECT DISTINCT
    _original_doc_id,
    metadata->>'title' as title,
    metadata->>'authors' as authors,
    metadata->>'year' as year,
    metadata->>'journal' as journal,
    metadata->>'keywords' as keywords
FROM scientific_papers_kb
ORDER BY metadata->>'year' DESC, metadata->>'title';


-- 13.2 Exporter un document complet avec tous ses chunks
SELECT
    _original_doc_id,
    chunk_content,
    metadata->>'title' as title,
    metadata
FROM scientific_papers_kb
WHERE _original_doc_id = '<document-id>'
ORDER BY chunk_index;


-- ============================================================================
-- FIN DES REQUÊTES
-- ============================================================================

-- Pour plus d'exemples, consultez :
-- - GUIDE_RAG_PDF_SCIENTIFIQUE.md : Guide complet
-- - README_RAG_SCIENTIFIC_PAPERS.md : Quick start
-- - example_rag_scientific_papers.py : Exemple Python
