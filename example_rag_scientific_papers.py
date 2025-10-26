#!/usr/bin/env python3
"""
Exemple d'utilisation du système RAG pour articles scientifiques avec Claude via MCP
Ce script démontre comment interagir avec MindsDB pour créer et utiliser un système RAG
"""

import requests
import json
from typing import List, Dict, Any


class MindsDBRAGClient:
    """Client pour interagir avec MindsDB et le système RAG"""

    def __init__(self, base_url: str = "http://localhost:47334", api_key: str = None):
        """
        Initialiser le client MindsDB

        Args:
            base_url: URL de base de MindsDB (par défaut localhost:47334)
            api_key: Clé API si authentification requise
        """
        self.base_url = base_url
        self.headers = {
            "Content-Type": "application/json"
        }
        if api_key:
            self.headers["Authorization"] = f"Bearer {api_key}"

    def execute_sql(self, query: str) -> Dict[str, Any]:
        """
        Exécuter une requête SQL sur MindsDB

        Args:
            query: Requête SQL à exécuter

        Returns:
            Résultat de la requête
        """
        url = f"{self.base_url}/api/sql/query"
        payload = {"query": query}

        response = requests.post(url, json=payload, headers=self.headers)
        response.raise_for_status()

        return response.json()

    def setup_knowledge_base(
        self,
        kb_name: str,
        embedding_provider: str = "openai",
        embedding_model: str = "text-embedding-3-large",
        embedding_api_key: str = None,
        use_reranking: bool = True
    ) -> Dict[str, Any]:
        """
        Créer une knowledge base pour les articles scientifiques

        Args:
            kb_name: Nom de la knowledge base
            embedding_provider: Fournisseur d'embeddings (openai, bedrock, etc.)
            embedding_model: Modèle d'embedding à utiliser
            embedding_api_key: Clé API pour les embeddings
            use_reranking: Activer le reranking

        Returns:
            Résultat de la création
        """
        reranking_config = ""
        if use_reranking:
            reranking_config = f""",
            reranking_model = {{
                "provider": "{embedding_provider}",
                "model_name": "gpt-4o",
                "api_key": "{embedding_api_key}"
            }}"""

        query = f"""
        CREATE KNOWLEDGE_BASE {kb_name}
        USING
            embedding_model = {{
                "provider": "{embedding_provider}",
                "model_name": "{embedding_model}",
                "api_key": "{embedding_api_key}"
            }}{reranking_config},
            content_columns = ['content'],
            id_column = 'doc_id',
            metadata_columns = ['title', 'authors', 'year', 'journal', 'keywords'];
        """

        return self.execute_sql(query)

    def insert_paper(
        self,
        kb_name: str,
        content: str,
        title: str,
        authors: str,
        year: int,
        journal: str,
        keywords: str = None,
        doc_id: str = None
    ) -> Dict[str, Any]:
        """
        Insérer un article scientifique dans la knowledge base

        Args:
            kb_name: Nom de la knowledge base
            content: Contenu de l'article
            title: Titre
            authors: Auteurs
            year: Année
            journal: Journal/Conférence
            keywords: Mots-clés (optionnel)
            doc_id: ID du document (optionnel)

        Returns:
            Résultat de l'insertion
        """
        # Escape single quotes in content
        content = content.replace("'", "''")
        title = title.replace("'", "''")
        authors = authors.replace("'", "''")
        journal = journal.replace("'", "''")

        doc_id_clause = f"'{doc_id}'" if doc_id else "HASH(content)"
        keywords_value = f"'{keywords}'" if keywords else "NULL"

        query = f"""
        INSERT INTO {kb_name} (content, title, authors, year, journal, keywords, doc_id)
        VALUES (
            '{content}',
            '{title}',
            '{authors}',
            {year},
            '{journal}',
            {keywords_value},
            {doc_id_clause}
        );
        """

        return self.execute_sql(query)

    def search_papers(
        self,
        kb_name: str,
        search_query: str,
        limit: int = 5,
        year_filter: int = None
    ) -> List[Dict[str, Any]]:
        """
        Rechercher dans les articles scientifiques

        Args:
            kb_name: Nom de la knowledge base
            search_query: Requête de recherche
            limit: Nombre maximum de résultats
            year_filter: Filtrer par année (optionnel)

        Returns:
            Liste des résultats
        """
        year_clause = f"AND metadata->>'year' >= '{year_filter}'" if year_filter else ""

        query = f"""
        SELECT
            chunk_content,
            metadata->>'title' as title,
            metadata->>'authors' as authors,
            metadata->>'year' as year,
            metadata->>'journal' as journal,
            distance
        FROM {kb_name}
        WHERE search_query = '{search_query}'
        {year_clause}
        ORDER BY distance ASC
        LIMIT {limit};
        """

        result = self.execute_sql(query)
        return result.get('data', [])

    def setup_claude_agent(
        self,
        agent_name: str,
        kb_name: str,
        anthropic_api_key: str,
        model_name: str = "claude-3-sonnet-20240229"
    ) -> Dict[str, Any]:
        """
        Créer un agent Claude avec accès à la knowledge base

        Args:
            agent_name: Nom de l'agent
            kb_name: Nom de la knowledge base
            anthropic_api_key: Clé API Anthropic
            model_name: Modèle Claude à utiliser

        Returns:
            Résultat de la création
        """
        # 1. Créer l'engine Anthropic
        engine_query = f"""
        CREATE ML_ENGINE anthropic_engine_{agent_name}
        FROM anthropic
        USING
            anthropic_api_key = '{anthropic_api_key}';
        """
        self.execute_sql(engine_query)

        # 2. Créer le modèle conversationnel
        model_query = f"""
        CREATE MODEL {agent_name}_model
        PREDICT answer
        USING
            engine = 'langchain',
            anthropic_api_key = '{anthropic_api_key}',
            model_name = '{model_name}',
            mode = 'conversational',
            user_column = 'question',
            assistant_column = 'answer',
            max_tokens = 2000,
            temperature = 0.3,
            prompt_template = 'You are a scientific research assistant specialized in analyzing academic papers. Provide detailed, accurate answers based on the provided context. Always cite specific papers when making claims.';
        """
        self.execute_sql(model_query)

        # 3. Créer le skill de retrieval
        skill_query = f"""
        CREATE SKILL {agent_name}_skill
        USING
            type = 'knowledge_base',
            source = '{kb_name}',
            description = 'Scientific papers database containing research articles';
        """
        self.execute_sql(skill_query)

        # 4. Créer l'agent
        agent_query = f"""
        CREATE AGENT {agent_name}
        USING
            model = '{agent_name}_model',
            skills = ['{agent_name}_skill'];
        """

        return self.execute_sql(agent_query)

    def ask_agent(
        self,
        agent_name: str,
        question: str
    ) -> str:
        """
        Poser une question à l'agent

        Args:
            agent_name: Nom de l'agent
            question: Question à poser

        Returns:
            Réponse de l'agent
        """
        question = question.replace("'", "''")

        query = f"""
        SELECT answer
        FROM {agent_name}
        WHERE question = '{question}';
        """

        result = self.execute_sql(query)
        data = result.get('data', [])

        if data and len(data) > 0:
            return data[0].get('answer', '')
        return ''


def main():
    """Exemple d'utilisation du système RAG"""

    # Configuration
    OPENAI_API_KEY = "sk-your-openai-key"
    ANTHROPIC_API_KEY = "sk-ant-your-anthropic-key"
    KB_NAME = "scientific_papers_kb"
    AGENT_NAME = "research_agent"

    # Initialiser le client
    client = MindsDBRAGClient()

    print("=" * 80)
    print("Système RAG pour Articles Scientifiques avec Claude")
    print("=" * 80)

    # 1. Créer la Knowledge Base
    print("\n[1/4] Création de la knowledge base...")
    try:
        client.setup_knowledge_base(
            kb_name=KB_NAME,
            embedding_provider="openai",
            embedding_model="text-embedding-3-large",
            embedding_api_key=OPENAI_API_KEY,
            use_reranking=True
        )
        print("✓ Knowledge base créée avec succès")
    except Exception as e:
        print(f"⚠ Knowledge base existe déjà ou erreur: {e}")

    # 2. Insérer des articles d'exemple
    print("\n[2/4] Insertion d'articles scientifiques...")

    papers = [
        {
            "content": """Deep learning has revolutionized medical image analysis.
            Convolutional Neural Networks (CNNs) have shown remarkable performance in
            tasks such as image classification, segmentation, and detection.
            ResNet and U-Net architectures are particularly popular for medical imaging.
            Recent advances include Vision Transformers which outperform CNNs on some tasks.
            The main challenge remains the limited availability of labeled medical data.""",
            "title": "Deep Learning for Medical Image Analysis: A Survey",
            "authors": "Smith, J., Johnson, M., Williams, K.",
            "year": 2023,
            "journal": "IEEE Transactions on Medical Imaging",
            "keywords": "deep learning, medical imaging, CNN, transformer"
        },
        {
            "content": """Natural Language Processing (NLP) techniques enable automated extraction
            of clinical insights from electronic health records. Named Entity Recognition (NER)
            and relation extraction are key tasks. BERT-based models have achieved state-of-the-art
            results on clinical text. GPT models show promise for clinical documentation automation.
            Main challenges include handling medical terminology and ensuring patient privacy.""",
            "title": "NLP in Clinical Text Mining: Opportunities and Challenges",
            "authors": "Lee, S., Chen, W., Rodriguez, A.",
            "year": 2024,
            "journal": "Journal of Biomedical Informatics",
            "keywords": "NLP, clinical text, BERT, GPT, EHR"
        },
        {
            "content": """Generative Adversarial Networks (GANs) have emerged as powerful tools
            for medical image synthesis. They can generate realistic medical images for data
            augmentation, helping address the data scarcity problem. CycleGAN enables
            unpaired image-to-image translation between different imaging modalities.
            StyleGAN produces high-quality synthetic medical images. Applications include
            training data augmentation and privacy-preserving data sharing.""",
            "title": "GANs for Medical Image Synthesis: A Comprehensive Review",
            "authors": "Zhang, Y., Kumar, R., Patel, D.",
            "year": 2023,
            "journal": "Medical Image Analysis",
            "keywords": "GAN, image synthesis, data augmentation, medical imaging"
        }
    ]

    for i, paper in enumerate(papers, 1):
        try:
            client.insert_paper(kb_name=KB_NAME, **paper)
            print(f"  ✓ Article {i}/3 inséré: {paper['title'][:50]}...")
        except Exception as e:
            print(f"  ⚠ Erreur insertion article {i}: {e}")

    # 3. Créer l'agent Claude
    print(f"\n[3/4] Création de l'agent Claude '{AGENT_NAME}'...")
    try:
        client.setup_claude_agent(
            agent_name=AGENT_NAME,
            kb_name=KB_NAME,
            anthropic_api_key=ANTHROPIC_API_KEY,
            model_name="claude-3-sonnet-20240229"
        )
        print("✓ Agent créé avec succès")
    except Exception as e:
        print(f"⚠ Agent existe déjà ou erreur: {e}")

    # 4. Tester le système
    print("\n[4/4] Test du système RAG...")
    print("-" * 80)

    # Test 1: Recherche simple
    print("\n🔍 Test 1: Recherche sémantique")
    print("Query: 'transformer architectures in medical imaging'")
    results = client.search_papers(
        kb_name=KB_NAME,
        search_query="transformer architectures in medical imaging",
        limit=3
    )
    print(f"\nTrouvé {len(results)} résultat(s):")
    for i, result in enumerate(results, 1):
        print(f"\n  [{i}] {result.get('title', 'N/A')}")
        print(f"      Auteurs: {result.get('authors', 'N/A')}")
        print(f"      Année: {result.get('year', 'N/A')}")
        print(f"      Distance: {result.get('distance', 'N/A'):.4f}")
        content = result.get('chunk_content', '')[:150]
        print(f"      Extrait: {content}...")

    # Test 2: Question à l'agent
    print("\n" + "=" * 80)
    print("🤖 Test 2: Question à l'agent Claude")
    question = "What are the main deep learning architectures used in medical imaging according to the papers?"
    print(f"Question: {question}")
    print("\nRéponse de Claude:")
    print("-" * 80)

    try:
        answer = client.ask_agent(AGENT_NAME, question)
        print(answer)
    except Exception as e:
        print(f"⚠ Erreur lors de la question: {e}")

    # Test 3: Question comparative
    print("\n" + "=" * 80)
    print("🤖 Test 3: Analyse comparative")
    question = "Compare the different AI techniques for medical data mentioned in the papers. What are their main applications and challenges?"
    print(f"Question: {question}")
    print("\nRéponse de Claude:")
    print("-" * 80)

    try:
        answer = client.ask_agent(AGENT_NAME, question)
        print(answer)
    except Exception as e:
        print(f"⚠ Erreur lors de la question: {e}")

    print("\n" + "=" * 80)
    print("✅ Tests terminés !")
    print("=" * 80)

    # Afficher les commandes utiles
    print("\n📚 Commandes SQL utiles:")
    print(f"  - Voir la KB: SELECT * FROM {KB_NAME} LIMIT 10;")
    print(f"  - Rechercher: SELECT * FROM {KB_NAME} WHERE search_query = 'votre query';")
    print(f"  - Demander à l'agent: SELECT answer FROM {AGENT_NAME} WHERE question = 'votre question';")
    print(f"  - Décrire la KB: DESCRIBE KNOWLEDGE_BASE {KB_NAME};")
    print(f"  - Lister les agents: SHOW AGENTS;")


if __name__ == "__main__":
    main()
