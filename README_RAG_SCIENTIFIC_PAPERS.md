# RAG avec Articles Scientifiques PDF et Claude via MCP

Ce dossier contient tout ce dont vous avez besoin pour créer un système RAG (Retrieval-Augmented Generation) permettant d'analyser des articles scientifiques en PDF avec Claude via le protocole MCP dans MindsDB.

## 🚀 Démarrage Rapide (5 minutes)

### Prérequis

- MindsDB installé et en cours d'exécution
- Clé API OpenAI (pour les embeddings)
- Clé API Anthropic (pour Claude)

### Installation

```bash
# 1. Assurez-vous que MindsDB est en cours d'exécution
docker ps | grep mindsdb

# 2. Installez les dépendances Python (si vous utilisez le script Python)
pip install requests
```

### Configuration Rapide

1. **Ouvrez l'interface MindsDB** : http://localhost:47334

2. **Créez votre système RAG** :

```sql
-- Étape 1 : Créer l'engine Anthropic
CREATE ML_ENGINE anthropic_engine
FROM anthropic
USING anthropic_api_key = 'votre-clé-anthropic';

-- Étape 2 : Créer la Knowledge Base
CREATE KNOWLEDGE_BASE scientific_papers_kb
USING
    embedding_model = {
        "provider": "openai",
        "model_name": "text-embedding-3-large",
        "api_key": "votre-clé-openai"
    },
    content_columns = ['content'],
    metadata_columns = ['title', 'authors', 'year'];

-- Étape 3 : Uploader et insérer vos PDFs
-- (Uploadez d'abord vos PDFs via l'interface GUI)
INSERT INTO scientific_papers_kb (content, title, authors, year)
SELECT content, title, authors, year FROM files.vos_pdfs;

-- Étape 4 : Créer le modèle Claude
CREATE MODEL claude_model
PREDICT answer
USING
    engine = 'langchain',
    anthropic_api_key = 'votre-clé-anthropic',
    model_name = 'claude-3-sonnet-20240229',
    mode = 'conversational';

-- Étape 5 : Créer le skill et l'agent
CREATE SKILL papers_skill
USING
    type = 'knowledge_base',
    source = 'scientific_papers_kb';

CREATE AGENT research_agent
USING
    model = 'claude_model',
    skills = ['papers_skill'];

-- Étape 6 : Poser des questions !
SELECT answer
FROM research_agent
WHERE question = 'What are the main findings about transformers?';
```

## 📁 Fichiers Inclus

### 1. GUIDE_RAG_PDF_SCIENTIFIQUE.md

**Guide complet et détaillé** avec :
- Explications de l'architecture
- Configurations pour tous les fournisseurs (OpenAI, Azure, Bedrock, Ollama)
- Exemples SQL avancés
- Meilleures pratiques
- Cas d'usage réels
- Dépannage

👉 **Lisez ce fichier pour une compréhension approfondie**

### 2. example_rag_scientific_papers.py

**Script Python d'exemple** qui montre comment :
- Créer une knowledge base programmatiquement
- Insérer des articles
- Créer un agent Claude
- Poser des questions via l'API

```bash
# Modifier les clés API dans le script puis lancer :
python example_rag_scientific_papers.py
```

### 3. README_RAG_SCIENTIFIC_PAPERS.md (ce fichier)

Guide de démarrage rapide et vue d'ensemble.

## 🎯 Cas d'Usage

### 1. Recherche Littéraire

Analysez rapidement des centaines d'articles scientifiques :

```sql
SELECT answer FROM research_agent
WHERE question = 'Summarize all papers about deep learning in medical imaging from 2023-2024';
```

### 2. Comparaison de Méthodologies

```sql
SELECT answer FROM research_agent
WHERE question = 'Compare ResNet vs Vision Transformers based on the papers';
```

### 3. Extraction de Datasets

```sql
SELECT answer FROM research_agent
WHERE question = 'List all public datasets mentioned in the papers';
```

### 4. Veille Technologique

```sql
SELECT answer FROM research_agent
WHERE question = 'What are the emerging trends in AI for drug discovery?';
```

## 🔧 Architecture du Système

```
┌─────────────────────┐
│   PDFs Scientifiques│
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│  PyMuPDF Loader     │ ← Extraction automatique du texte
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│  Chunking/Splitting │ ← Découpage intelligent
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│  Embedding Model    │ ← OpenAI/Bedrock/Azure/Ollama
│  (text-embedding)   │
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│   Vector Store      │ ← ChromaDB ou PGVector
│  (Knowledge Base)   │
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│   Retrieval +       │ ← Recherche sémantique
│   Reranking         │    + Re-ranking
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│   Claude Model      │ ← Génération de réponses
│   (via Anthropic)   │
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│    Agent            │ ← Orchestration intelligente
└──────────┬──────────┘
           │
           ▼
┌─────────────────────┐
│    MCP Server       │ ← Interface standard
└──────────┬──────────┘
           │
           ▼
    Utilisateur
```

## 🌟 Fonctionnalités Clés

### ✅ Support PDF Natif
- Extraction automatique via PyMuPDF
- Chunking intelligent avec préservation du contexte
- Métadonnées préservées (titre, auteurs, année, etc.)

### ✅ Embeddings Flexibles
Supporté :
- **OpenAI** : text-embedding-3-large/small, ada-002
- **Azure OpenAI** : Vos déploiements Azure
- **AWS Bedrock** : amazon.titan-embed-text
- **Google** : text-embedding-004
- **Ollama** : Modèles locaux gratuits (nomic-embed-text)

### ✅ Reranking Avancé
- Améliore la pertinence des résultats
- Méthodes : multi-class (4 niveaux) ou binary
- Compatible avec tous les fournisseurs LLM

### ✅ Intégration Claude
- claude-3-opus : Maximum de capacité
- claude-3-sonnet : Bon équilibre
- claude-instant : Rapide et économique

### ✅ Agents Intelligents
- Accès automatique à la knowledge base
- Orchestration des requêtes
- Mémoire conversationnelle

### ✅ Protocole MCP
- Standard ouvert pour l'interaction avec les modèles
- API unifiée
- Compatible avec outils externes

## 📊 Exemples de Requêtes

### Recherche Simple

```sql
SELECT chunk_content, metadata->>'title' as title
FROM scientific_papers_kb
WHERE search_query = 'transformers in NLP'
LIMIT 5;
```

### Recherche avec Filtres

```sql
SELECT *
FROM scientific_papers_kb
WHERE search_query = 'deep learning medical imaging'
  AND metadata->>'year' >= '2023'
  AND metadata->>'journal' LIKE '%Nature%'
ORDER BY distance ASC;
```

### Questions à l'Agent

```sql
-- Question factuelle
SELECT answer FROM research_agent
WHERE question = 'What datasets are commonly used for medical image segmentation?';

-- Analyse comparative
SELECT answer FROM research_agent
WHERE question = 'Compare supervised vs self-supervised learning approaches';

-- Synthèse
SELECT answer FROM research_agent
WHERE question = 'Summarize the main challenges in clinical NLP';
```

## 🔍 Recherche Avancée

### Par Métadonnées

```sql
-- Papers d'un auteur spécifique
SELECT DISTINCT metadata->>'title' as title
FROM scientific_papers_kb
WHERE metadata->>'authors' LIKE '%Smith%';

-- Distribution par année
SELECT
    metadata->>'year' as year,
    COUNT(*) as num_papers
FROM scientific_papers_kb
GROUP BY metadata->>'year'
ORDER BY year DESC;
```

### Analyse Statistique

```sql
-- Nombre de documents et chunks
SELECT
    COUNT(DISTINCT _original_doc_id) as num_documents,
    COUNT(*) as num_chunks
FROM scientific_papers_kb;

-- Papers les plus cités (par nombre de recherches)
SELECT
    metadata->>'title' as title,
    COUNT(*) as times_retrieved
FROM scientific_papers_kb
WHERE search_query = 'machine learning'
GROUP BY metadata->>'title'
ORDER BY times_retrieved DESC
LIMIT 10;
```

## 🛠️ Configuration Avancée

### Ajuster le Chunking

```sql
CREATE KNOWLEDGE_BASE my_kb
USING
    embedding_model = {...},
    preprocessing = {
        "chunk_size": 1500,        -- Caractères par chunk
        "chunk_overlap": 200,      -- Overlap entre chunks
        "split_method": "recursive" -- Méthode de split
    };
```

### Vector Store Personnalisé (PGVector)

```sql
CREATE DATABASE my_pgvector
WITH ENGINE = 'pgvector',
PARAMETERS = {
    "host": "localhost",
    "port": 5432,
    "database": "vectors",
    "user": "postgres",
    "password": "password",
    "distance": "cosine"
};

CREATE KNOWLEDGE_BASE my_kb
USING
    storage = my_pgvector.vectors_table,
    ...
```

## 🔐 Sécurité et Bonnes Pratiques

### Variables d'Environnement

Au lieu de mettre les clés API en dur :

```sql
-- Utiliser les variables d'environnement
CREATE KNOWLEDGE_BASE my_kb
USING
    embedding_model = {
        "provider": "openai",
        "api_key": from_env('OPENAI_API_KEY')
    };
```

### Gestion des Coûts

```sql
-- Utiliser des modèles économiques
embedding_model = {
    "provider": "openai",
    "model_name": "text-embedding-ada-002"  -- Moins cher que 3-large
}

-- Ou utiliser Ollama (gratuit, local)
embedding_model = {
    "provider": "ollama",
    "model_name": "nomic-embed-text",
    "base_url": "http://localhost:11434"
}
```

## 📈 Performance

### Optimisations

1. **Reranking sélectif** : N'activez que si nécessaire
2. **Chunk size optimal** : 1000-1500 pour les papers scientifiques
3. **Batch insertions** : Insérez plusieurs papers à la fois
4. **Index vectors** : PGVector offre de meilleures performances à grande échelle

### Monitoring

```sql
-- Vérifier le status d'insertion
DESCRIBE KNOWLEDGE_BASE scientific_papers_kb;

-- Voir les dernières insertions
SELECT
    metadata->>'title',
    _created_at
FROM scientific_papers_kb
ORDER BY _created_at DESC
LIMIT 10;
```

## 🐛 Dépannage

### Problème : "No results found"

**Solutions** :
1. Vérifiez que les données sont bien insérées : `SELECT COUNT(*) FROM your_kb;`
2. Testez avec une requête plus générale
3. Ajustez les paramètres de chunking

### Problème : Résultats non pertinents

**Solutions** :
1. Activez le reranking
2. Augmentez la chunk_overlap
3. Utilisez un meilleur modèle d'embedding (text-embedding-3-large)

### Problème : Claude ne répond pas correctement

**Solutions** :
1. Améliorez le prompt_template
2. Augmentez max_tokens
3. Utilisez claude-3-opus au lieu de sonnet

### Problème : Trop lent

**Solutions** :
1. Passez à un modèle d'embedding plus rapide
2. Réduisez le nombre de résultats récupérés
3. Désactivez le reranking
4. Utilisez Ollama en local

## 📚 Ressources

### Documentation MindsDB
- [Knowledge Bases](https://docs.mindsdb.com/mindsdb_sql/knowledge_bases/create)
- [Agents](https://docs.mindsdb.com/agents/agent)
- [Anthropic Integration](https://docs.mindsdb.com/integrations/ai-engines/anthropic)

### Code Source Pertinent
- RAG Handler: `/mindsdb/integrations/handlers/rag_handler/`
- Knowledge Base: `/mindsdb/interfaces/knowledge_base/`
- PDF Loader: `/mindsdb/integrations/utilities/rag/loaders/file_loader.py`
- MCP Server: `/mindsdb/api/mcp/`

### Exemples
- Tests unitaires: `/tests/unit/executor/test_knowledge_base.py`
- Chatbot avec KB: `/docs/use-cases/ai_agents/create-chatbot-kb.mdx`

## 💡 Conseils Pro

### Pour la Recherche Académique

1. **Métadonnées riches** : Incluez DOI, abstract, keywords
2. **Chunking adapté** : Papers scientifiques = 1500 chars avec 200 overlap
3. **Reranking activé** : Essentiel pour la précision
4. **Prompts spécialisés** : Demandez des citations, méthodologies, etc.

### Pour la Production

1. **PGVector** : Meilleure performance que ChromaDB à grande échelle
2. **Monitoring** : Trackez les erreurs d'insertion
3. **Backups** : Sauvegardez régulièrement votre vector store
4. **Rate limiting** : Respectez les limites des APIs

### Pour l'Économie

1. **Ollama local** : Gratuit pour embeddings
2. **Claude Sonnet** : Bon équilibre coût/performance
3. **Batch processing** : Insérez en lots
4. **Cache** : Réutilisez les embeddings

## 🤝 Support

Pour questions et issues :
- MindsDB : https://github.com/mindsdb/mindsdb/issues
- Slack MindsDB : https://mindsdb.com/joincommunity
- Documentation : https://docs.mindsdb.com

## 📄 License

Ces exemples sont fournis à titre éducatif. Consultez la licence MindsDB pour plus de détails.

---

**Bon RAG ! 🚀**

Créé avec ❤️ pour faciliter l'analyse d'articles scientifiques avec l'IA
