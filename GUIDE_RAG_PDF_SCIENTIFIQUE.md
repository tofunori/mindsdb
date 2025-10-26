# Guide : RAG avec PDFs Scientifiques et Claude via MCP dans MindsDB

Ce guide vous montre comment configurer un système RAG (Retrieval-Augmented Generation) pour analyser des articles scientifiques en PDF avec Claude via le protocole MCP dans MindsDB.

## Vue d'ensemble de l'architecture

```
PDFs Scientifiques
    ↓
Chargement & Extraction (PyMuPDF)
    ↓
Chunking & Preprocessing
    ↓
Embeddings (OpenAI/Bedrock/Azure)
    ↓
Vector Store (ChromaDB/PGVector)
    ↓
Knowledge Base MindsDB
    ↓
Agent avec Claude (Anthropic)
    ↓
MCP Server ← → Interface utilisateur
```

## Prérequis

1. MindsDB installé (via Docker ou Docker Desktop)
2. Clé API d'un fournisseur d'embeddings (OpenAI, Azure OpenAI, Bedrock, Google, ou Ollama)
3. Clé API Anthropic (pour Claude)
4. PDFs de vos articles scientifiques

## Étape 1 : Configuration de l'Engine Anthropic pour Claude

Créez d'abord le moteur AI pour Claude :

```sql
-- Créer le moteur Anthropic
CREATE ML_ENGINE anthropic_engine
FROM anthropic
USING
    anthropic_api_key = 'votre-clé-api-anthropic';
```

## Étape 2 : Créer la Knowledge Base

### Option A : Avec OpenAI (Recommandé pour commencer)

```sql
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    -- Modèle d'embedding
    embedding_model = {
        "provider": "openai",
        "model_name": "text-embedding-3-large",
        "api_key": "sk-votre-clé-openai"
    },
    -- Modèle de reranking (optionnel mais améliore la qualité)
    reranking_model = {
        "provider": "openai",
        "model_name": "gpt-4o",
        "api_key": "sk-votre-clé-openai"
    },
    -- Configuration des colonnes
    content_columns = ['content'],
    id_column = 'doc_id',
    metadata_columns = ['title', 'authors', 'year', 'journal'];
```

### Option B : Avec Azure OpenAI

```sql
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    embedding_model = {
        "provider": "azure_openai",
        "model_name": "text-embedding-3-large",
        "api_key": "votre-clé-azure",
        "base_url": "https://votre-instance.openai.azure.com/",
        "api_version": "2024-02-01"
    },
    reranking_model = {
        "provider": "azure_openai",
        "model_name": "gpt-4o",
        "api_key": "votre-clé-azure",
        "base_url": "https://votre-instance.openai.azure.com/",
        "api_version": "2024-02-01"
    },
    content_columns = ['content'],
    id_column = 'doc_id',
    metadata_columns = ['title', 'authors', 'year', 'journal'];
```

### Option C : Avec AWS Bedrock

```sql
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    embedding_model = {
        "provider": "bedrock",
        "model_name": "amazon.titan-embed-text-v1",
        "aws_access_key_id": "votre-access-key",
        "aws_secret_access_key": "votre-secret-key",
        "aws_region_name": "us-east-1"
    },
    reranking_model = {
        "provider": "bedrock",
        "model_name": "anthropic.claude-3-sonnet-20240229-v1:0",
        "aws_access_key_id": "votre-access-key",
        "aws_secret_access_key": "votre-secret-key",
        "aws_region_name": "us-east-1"
    },
    content_columns = ['content'],
    id_column = 'doc_id',
    metadata_columns = ['title', 'authors', 'year', 'journal'];
```

### Option D : Avec Ollama (Local, gratuit)

```sql
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    embedding_model = {
        "provider": "ollama",
        "model_name": "nomic-embed-text",
        "base_url": "http://localhost:11434"
    },
    reranking_model = false,  -- Désactiver le reranking si pas nécessaire
    content_columns = ['content'],
    id_column = 'doc_id',
    metadata_columns = ['title', 'authors', 'year', 'journal'];
```

### Option E : Avec Vector Store Personnalisé (PGVector)

Si vous voulez utiliser votre propre base de données vectorielle PostgreSQL avec PGVector :

```sql
-- D'abord, connecter PGVector
CREATE DATABASE my_pgvector
WITH ENGINE = 'pgvector',
PARAMETERS = {
    "host": "localhost",
    "port": 5432,
    "database": "vectors_db",
    "user": "postgres",
    "password": "votre-password",
    "distance": "cosine"  -- ou "euclidean", "inner_product"
};

-- Ensuite créer la knowledge base avec ce storage
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    embedding_model = {
        "provider": "openai",
        "model_name": "text-embedding-3-large",
        "api_key": "sk-votre-clé"
    },
    storage = my_pgvector.scientific_papers_vectors,
    content_columns = ['content'],
    id_column = 'doc_id',
    metadata_columns = ['title', 'authors', 'year', 'journal'];
```

## Étape 3 : Charger les PDFs dans la Knowledge Base

### Méthode 1 : Upload via GUI puis INSERT

1. Uploadez vos PDFs via l'interface MindsDB (bouton "Upload File")
2. Les fichiers PDF seront automatiquement extraits et traités par PyMuPDF

```sql
-- Insérer depuis un fichier uploadé
INSERT INTO scientific_papers_kb (content, title, authors, year, journal, doc_id)
SELECT
    content,
    'Machine Learning in Healthcare' as title,
    'Smith et al.' as authors,
    2024 as year,
    'Nature Medicine' as journal,
    HASH(content) as doc_id
FROM files.article_ml_healthcare;
```

### Méthode 2 : Depuis une base de données

Si vos PDFs sont déjà dans une base de données :

```sql
-- Connecter la base de données source
CREATE DATABASE papers_db
WITH ENGINE = 'postgres',
PARAMETERS = {
    "host": "localhost",
    "port": 5432,
    "database": "papers",
    "user": "user",
    "password": "password"
};

-- Insérer les données
INSERT INTO scientific_papers_kb
SELECT
    pdf_content as content,
    paper_title as title,
    paper_authors as authors,
    publication_year as year,
    journal_name as journal,
    paper_id as doc_id
FROM papers_db.scientific_articles
WHERE publication_year >= 2020;
```

### Méthode 3 : Insertion manuelle pour tests

```sql
INSERT INTO scientific_papers_kb (content, title, authors, year, journal)
VALUES
    ('Deep learning models have shown remarkable performance in medical image analysis...',
     'Deep Learning for Medical Imaging',
     'Johnson et al.',
     2023,
     'IEEE Transactions on Medical Imaging'),
    ('Natural language processing techniques enable automated extraction of clinical insights...',
     'NLP in Clinical Text Mining',
     'Lee et al.',
     2024,
     'Journal of Biomedical Informatics');
```

## Étape 4 : Créer un Modèle Claude pour le RAG

Deux approches possibles :

### Approche A : Modèle Claude Direct

```sql
CREATE MODEL claude_paper_analyzer
PREDICT answer
USING
    engine = 'anthropic_engine',
    column = 'question',
    model = 'claude-3-sonnet-20240229',  -- ou claude-3-opus-20240229 pour plus de capacité
    max_tokens = 2000;
```

### Approche B : Modèle LangChain avec Claude (Recommandé)

```sql
CREATE MODEL claude_conversational
PREDICT answer
USING
    engine = 'langchain',
    input_column = 'question',
    anthropic_api_key = 'votre-clé-anthropic',
    model_name = 'claude-3-sonnet-20240229',
    mode = 'conversational',
    user_column = 'question',
    assistant_column = 'answer',
    max_tokens = 2000,
    temperature = 0.3,  -- Basse température pour plus de précision
    verbose = True,
    prompt_template = 'You are a scientific research assistant specialized in analyzing academic papers. Provide detailed, accurate answers based on the provided context.';
```

## Étape 5 : Créer un Skill de Retrieval

```sql
CREATE SKILL papers_retrieval
USING
    type = 'knowledge_base',
    source = 'scientific_papers_kb',
    description = 'Scientific papers database containing research articles about machine learning, healthcare, and biomedical applications';
```

## Étape 6 : Créer un Agent avec Claude

```sql
CREATE AGENT scientific_research_agent
USING
    model = 'claude_conversational',
    skills = ['papers_retrieval'],
    max_iterations = 5;
```

## Étape 7 : Utiliser le Système RAG

### Requêtes Simples sur la Knowledge Base

```sql
-- Recherche sémantique dans les papers
SELECT
    chunk_content,
    metadata->>'title' as title,
    metadata->>'authors' as authors,
    metadata->>'year' as year,
    distance
FROM scientific_papers_kb
WHERE search_query = 'deep learning applications in medical imaging'
LIMIT 5;
```

### Requêtes avec Filtres de Métadonnées

```sql
-- Rechercher uniquement dans les papers récents
SELECT
    chunk_content,
    metadata->>'title' as title,
    distance
FROM scientific_papers_kb
WHERE search_query = 'natural language processing'
    AND metadata->>'year' >= '2023'
ORDER BY distance ASC
LIMIT 10;
```

### Utiliser l'Agent pour des Questions Complexes

```sql
-- Poser une question à l'agent
SELECT answer
FROM scientific_research_agent
WHERE question = 'What are the main deep learning architectures used in medical image segmentation according to recent papers?';
```

```sql
-- Question avec contexte conversationnel
SELECT answer
FROM scientific_research_agent
WHERE question = 'Summarize the key findings about transformer models in biomedical NLP'
    AND context = '{"previous_queries": ["What are transformers?", "How are they used in medicine?"]}';
```

## Étape 8 : Intégration MCP (Model Context Protocol)

MindsDB expose automatiquement un serveur MCP qui permet d'interagir avec vos agents via le protocole MCP.

### Démarrer le Serveur MCP

Le serveur MCP est déjà intégré dans MindsDB. Pour l'utiliser programmatiquement :

```python
# Exemple Python utilisant le MCP client
from mindsdb.interfaces.agents.mcp_client_agent import MCPLangchainAgent

# L'agent MCP se connecte automatiquement au serveur MindsDB
# et peut exécuter des requêtes SQL
```

### Utiliser l'Agent MCP en Mode Interactif

```bash
# Via la ligne de commande (si disponible dans votre installation)
python mindsdb/interfaces/agents/run_mcp_agent.py \
    --agent scientific_research_agent \
    --interactive
```

### Interroger via MCP

Le serveur MCP expose des outils pour :

1. **Query Tool** : Exécuter des requêtes SQL
2. **List Databases Tool** : Lister les bases de données disponibles

Exemple de requête via MCP :

```json
{
  "tool": "query",
  "parameters": {
    "sql": "SELECT answer FROM scientific_research_agent WHERE question = 'What are the latest trends in AI for drug discovery?'"
  }
}
```

## Étape 9 : Créer un Chatbot (Optionnel)

Si vous voulez exposer votre système RAG via Slack ou MS Teams :

```sql
-- Connecter Slack
CREATE DATABASE my_slack
WITH ENGINE = 'slack',
PARAMETERS = {
    "token": "xoxb-votre-bot-token"
};

-- Créer le chatbot
CREATE CHATBOT scientific_papers_bot
USING
    database = 'my_slack',
    agent = 'scientific_research_agent',
    is_running = true;
```

## Requêtes Avancées

### 1. Analyse Multi-Papers avec Agrégation

```sql
SELECT
    metadata->>'year' as year,
    COUNT(*) as num_papers,
    AVG(distance) as avg_relevance
FROM scientific_papers_kb
WHERE search_query = 'transformer architectures'
GROUP BY metadata->>'year'
ORDER BY year DESC;
```

### 2. Recherche avec Reranking

```sql
-- Le reranking est automatique si configuré dans la KB
-- Il améliore la pertinence des résultats
SELECT
    chunk_content,
    metadata->>'title' as title,
    relevance_score  -- Score après reranking
FROM scientific_papers_kb
WHERE search_query = 'attention mechanisms in vision transformers'
ORDER BY relevance_score DESC
LIMIT 5;
```

### 3. Requêtes Complexes à l'Agent

```sql
-- Demander une synthèse comparative
SELECT answer
FROM scientific_research_agent
WHERE question = 'Compare the different approaches to few-shot learning in medical imaging across the papers in the database. Include specific examples and cite the papers.';
```

### 4. Extraction de Citations

```sql
-- Récupérer les chunks avec métadonnées pour citation
SELECT
    chunk_content,
    metadata->>'title' as title,
    metadata->>'authors' as authors,
    metadata->>'year' as year,
    metadata->>'journal' as journal,
    _original_doc_id as document_id
FROM scientific_papers_kb
WHERE search_query = 'convolutional neural networks medical diagnosis'
LIMIT 10;
```

## Gestion de la Knowledge Base

### Vérifier le Statut

```sql
DESCRIBE KNOWLEDGE_BASE scientific_papers_kb;
```

### Voir le Contenu

```sql
SELECT * FROM scientific_papers_kb LIMIT 10;
```

### Mettre à Jour des Documents

```sql
-- Supprimer les anciens documents d'un auteur
DELETE FROM scientific_papers_kb
WHERE metadata->>'authors' LIKE '%OldAuthor%';

-- Insérer les nouvelles versions
INSERT INTO scientific_papers_kb (content, title, authors, year, journal)
VALUES (...);
```

### Supprimer par ID

```sql
DELETE FROM scientific_papers_kb
WHERE _original_doc_id = 'document-123';
```

### Supprimer la Knowledge Base

```sql
DROP KNOWLEDGE_BASE scientific_papers_kb;
```

## Configuration du Preprocessing (Avancé)

Pour contrôler comment les PDFs sont découpés :

```sql
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    embedding_model = {...},
    preprocessing = {
        "chunk_size": 1500,        -- Taille des chunks (caractères)
        "chunk_overlap": 200,      -- Chevauchement entre chunks
        "split_method": "recursive" -- Méthode de découpage
    },
    content_columns = ['content'],
    metadata_columns = ['title', 'authors', 'year'];
```

## Meilleures Pratiques

### 1. Structuration des Métadonnées

Incluez toujours les métadonnées essentielles pour filtrer :
- `title` : Titre du paper
- `authors` : Auteurs
- `year` : Année de publication
- `journal` : Journal/Conférence
- `doi` : DOI si disponible
- `keywords` : Mots-clés
- `abstract` : Résumé (peut être en metadata ou content)

### 2. Chunking Optimal

Pour les papers scientifiques :
- **chunk_size** : 1000-1500 caractères (balance entre contexte et précision)
- **chunk_overlap** : 100-200 caractères (préserve le contexte)

### 3. Choix du Modèle Claude

- **claude-3-opus** : Maximum de capacité, meilleur pour analyses complexes
- **claude-3-sonnet** : Bon équilibre performance/coût
- **claude-instant** : Rapide et économique pour requêtes simples

### 4. Prompt Engineering

Configurez des prompts spécialisés :

```sql
CREATE MODEL claude_scientific
PREDICT answer
USING
    engine = 'langchain',
    anthropic_api_key = 'votre-clé',
    model_name = 'claude-3-sonnet-20240229',
    prompt_template = 'You are an expert scientific research assistant. When answering questions:
    1. Always cite specific papers when making claims
    2. Be precise about methodologies and results
    3. Acknowledge limitations and uncertainties
    4. Use scientific terminology appropriately
    5. Provide quantitative results when available

    Context: {context}
    Question: {question}
    Answer:';
```

### 5. Monitoring et Optimisation

```sql
-- Vérifier le nombre de documents
SELECT COUNT(DISTINCT _original_doc_id) as num_documents,
       COUNT(*) as num_chunks
FROM scientific_papers_kb;

-- Analyser la distribution par année
SELECT
    metadata->>'year' as year,
    COUNT(*) as count
FROM scientific_papers_kb
GROUP BY metadata->>'year'
ORDER BY year DESC;
```

## Cas d'Usage Avancés

### 1. Revue Systématique de Littérature

```sql
-- Identifier les papers pertinents pour une revue
SELECT answer
FROM scientific_research_agent
WHERE question = 'Identify all papers discussing the use of GANs in medical image synthesis. For each paper, provide: 1) Main contribution, 2) Dataset used, 3) Performance metrics, 4) Limitations mentioned.';
```

### 2. Veille Technologique

```sql
-- Analyser les tendances émergentes
SELECT answer
FROM scientific_research_agent
WHERE question = 'Based on papers from 2023-2024, what are the emerging trends in AI for drug discovery? Group findings by approach and highlight novel techniques.';
```

### 3. Comparaison de Méthodologies

```sql
SELECT answer
FROM scientific_research_agent
WHERE question = 'Compare ResNet, EfficientNet, and Vision Transformers for medical image classification based on the papers in the database. Create a comparison table with: architecture, parameters, accuracy on medical datasets, computational cost.';
```

### 4. Extraction de Datasets

```sql
SELECT answer
FROM scientific_research_agent
WHERE question = 'List all publicly available medical imaging datasets mentioned in the papers, with their characteristics (size, modality, disease type, availability).';
```

## Dépannage

### Problème : Embeddings trop lents

**Solution** : Utilisez un modèle d'embedding plus léger ou Ollama en local
```sql
-- Passer à un modèle plus rapide
embedding_model = {
    "provider": "openai",
    "model_name": "text-embedding-ada-002"  -- Plus rapide que 3-large
}
```

### Problème : Résultats pas pertinents

**Solution** : Activez le reranking et ajustez les paramètres
```sql
reranking_model = {
    "provider": "openai",
    "model_name": "gpt-4o",
    "api_key": "sk-...",
    "method": "multi-class"  -- Plus précis que binary
}
```

### Problème : Chunks trop petits/grands

**Solution** : Ajustez le preprocessing
```sql
preprocessing = {
    "chunk_size": 2000,      -- Augmenter pour plus de contexte
    "chunk_overlap": 300     -- Augmenter pour meilleure continuité
}
```

## Ressources Complémentaires

### Fichiers Importants dans le Codebase

- **RAG Handler** : `/mindsdb/integrations/handlers/rag_handler/`
- **Knowledge Base Controller** : `/mindsdb/interfaces/knowledge_base/controller.py`
- **PDF Loader** : `/mindsdb/integrations/utilities/rag/loaders/file_loader.py`
- **Anthropic Handler** : `/mindsdb/integrations/handlers/anthropic_handler/`
- **MCP Server** : `/mindsdb/api/mcp/`
- **MCP Agent** : `/mindsdb/interfaces/agents/mcp_client_agent.py`

### Documentation Officielle

- [MindsDB Knowledge Bases](https://docs.mindsdb.com/mindsdb_sql/knowledge_bases/create)
- [Anthropic Integration](https://docs.mindsdb.com/integrations/ai-engines/anthropic)
- [RAG Handler](https://docs.mindsdb.com/integrations/ai-engines/rag)
- [Agents et Skills](https://docs.mindsdb.com/agents/agent)

## Exemple Complet de Bout en Bout

```sql
-- 1. Créer l'engine Anthropic
CREATE ML_ENGINE anthropic_engine
FROM anthropic
USING anthropic_api_key = 'sk-ant-...';

-- 2. Créer la Knowledge Base
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    embedding_model = {
        "provider": "openai",
        "model_name": "text-embedding-3-large",
        "api_key": "sk-..."
    },
    reranking_model = {
        "provider": "openai",
        "model_name": "gpt-4o",
        "api_key": "sk-..."
    },
    content_columns = ['content'],
    id_column = 'doc_id',
    metadata_columns = ['title', 'authors', 'year', 'journal'];

-- 3. Charger des PDFs (après upload dans l'interface)
INSERT INTO scientific_papers_kb (content, title, authors, year, journal)
SELECT content, title, authors, year, journal
FROM files.my_scientific_papers;

-- 4. Créer le modèle Claude
CREATE MODEL claude_conversational
PREDICT answer
USING
    engine = 'langchain',
    anthropic_api_key = 'sk-ant-...',
    model_name = 'claude-3-sonnet-20240229',
    mode = 'conversational',
    max_tokens = 2000,
    prompt_template = 'You are a scientific research assistant. Provide detailed, accurate answers based on the provided research papers.';

-- 5. Créer le skill
CREATE SKILL papers_retrieval
USING
    type = 'knowledge_base',
    source = 'scientific_papers_kb',
    description = 'Database of scientific research papers';

-- 6. Créer l'agent
CREATE AGENT research_agent
USING
    model = 'claude_conversational',
    skills = ['papers_retrieval'];

-- 7. Utiliser le système
SELECT answer
FROM research_agent
WHERE question = 'What are the main findings about transformers in medical imaging from the papers?';
```

Voilà ! Vous avez maintenant un système RAG complet pour analyser vos articles scientifiques en PDF avec Claude via MCP.
