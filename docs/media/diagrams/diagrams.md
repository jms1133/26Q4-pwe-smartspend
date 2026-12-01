# Architekturdiagramm
```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'primaryColor': '#F8FAFC', 'primaryBorderColor': '#475569', 'primaryTextColor': '#1E293B', 'lineColor': '#64748B', 'clusterBkg': '#FFFFFF', 'clusterBorder': '#CBD5E1'}}}%%
flowchart LR
    subgraph Client["Browser"]
        UI["Flutter Web<br/>provider (State)"]
        GEN["Generierter API-Client<br/>(/openapi)"]
        UI --> GEN
    end

    SPEC[/"api.yaml<br/>OpenAPI 3.0<br/>Single Source of Truth"/]

    subgraph Server["Dart-Server (shelf)"]
        MW["Middleware<br/>CORS · Auth (JWT)"]
        H["Handler<br/>/expenses · /categories<br/>/classify · /auth (Rate-Limit)"]
        AI["AiService<br/>Prompt + defensives Parsen"]
        MW --> H
        H --> AI
    end

    subgraph Docker["Docker"]
        DB[("PostgreSQL 16<br/>versionierte Migrationen")]
    end

    LLM["gpt-6-luna<br/>(API-Key nur serverseitig)"]

    GEN -- "HTTP/JSON<br/>Bearer-Token" --> MW
    H -- "SQL" --> DB
    AI -- "HTTPS" --> LLM
    SPEC -. "generiert" .-> GEN
    SPEC -. "Vertrag" .-> H

    style SPEC fill:#FEF3C7,stroke:#D97706,color:#1E293B
    style LLM fill:#FEF3C7,stroke:#D97706,color:#1E293B
```

# ER

```Mermaid
%%{init: {'theme': 'base', 'themeVariables': {'primaryColor': '#F8FAFC', 'primaryBorderColor': '#475569', 'primaryTextColor': '#1E293B', 'lineColor': '#64748B'}}}%%
erDiagram
    users ||--o{ categories : "besitzt (CASCADE)"
    users ||--o{ expenses : "besitzt (CASCADE)"
    categories ||--o{ expenses : "ordnet zu"

    users {
        int id PK
        text username UK "lower(username)"
        text password_hash "bcrypt"
        timestamptz created_at
    }

    categories {
        int id PK "UNIQUE (user_id, id)"
        int user_id FK
        text name "UNIQUE (user_id, lower)"
    }

    expenses {
        int id PK
        int user_id FK "Composite FK"
        int category_id FK "→ categories(user_id, id)"
        text title
        text subcategory "optional (KI)"
        text description "KI-Kommentar"
        numeric amount "NUMERIC(12,2)"
        timestamptz timestamp
        smallint verdict "CHECK -2..+2"
    }
```
