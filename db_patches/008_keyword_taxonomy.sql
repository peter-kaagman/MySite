-- MySite content migration for the reviewed taxonomy, 28 December 2026 (#164).
-- Apply after 007_keyword_abstract.sql, ONCE, to the original production snapshot.
-- sqlite3 -bail DATABASE < db_patches/008_keyword_taxonomy.sql
-- The research/test database was already changed manually: do not run it there.
-- The guard checks the expected identities of all 54 old keywords and all 28
-- non-deleted articles. If production has diverged, stop and review the mapping.
PRAGMA foreign_keys = ON;
BEGIN IMMEDIATE;

CREATE TEMP TABLE _taxonomy_old_keywords (
    keyword_id INTEGER PRIMARY KEY,
    title TEXT NOT NULL,
    slug TEXT NOT NULL UNIQUE
);
INSERT INTO _taxonomy_old_keywords VALUES
    (1, 'API', 'api'),
    (2, 'ArduCam', 'arducam'),
    (3, 'ArgoCD', 'argocd'),
    (4, 'Architectuur', 'architectuur'),
    (5, 'Automatisering', 'automatisering'),
    (6, 'Azure Automation', 'azure-automation'),
    (7, 'Brood bakken', 'brood-bakken'),
    (8, 'Caching', 'caching'),
    (9, 'Cloudarchitectuur', 'cloudarchitectuur'),
    (10, 'Containers', 'containers'),
    (11, 'Dancer2', 'dancer2'),
    (12, 'Desem', 'desem'),
    (13, 'Docker', 'docker'),
    (14, 'EduTeams', 'eduteams'),
    (15, 'ESP32', 'esp32'),
    (16, 'ESP8266', 'esp8266'),
    (17, 'Firmware', 'firmware'),
    (18, 'Flask', 'flask'),
    (19, 'GitOps', 'gitops'),
    (20, 'Google OAuth', 'google-oauth'),
    (21, 'Governance', 'governance'),
    (22, 'Hardware', 'hardware'),
    (23, 'HelloID', 'helloid'),
    (24, 'Identity', 'identity'),
    (25, 'JSON-LD', 'json-ld'),
    (26, 'k3s', 'k3s'),
    (27, 'Kubernetes', 'kubernetes'),
    (28, 'Markdown', 'markdown'),
    (29, 'Memcached', 'memcached'),
    (30, 'Metrics', 'metrics'),
    (31, 'Microcontrollers', 'microcontrollers'),
    (32, 'MicroK8s', 'microk8s'),
    (33, 'Microsoft Graph', 'microsoft-graph'),
    (34, 'Microsoft Teams', 'microsoft-teams'),
    (35, 'Monitoring', 'monitoring'),
    (36, 'OAuth2', 'oauth2'),
    (37, 'Observability', 'observability'),
    (38, 'Open Source', 'open-source'),
    (39, 'Performance', 'performance'),
    (40, 'Perl', 'perl'),
    (41, 'Prometheus', 'prometheus'),
    (42, 'Python', 'python'),
    (43, 'Scope Creep', 'scope-creep'),
    (44, 'SEO', 'seo'),
    (45, 'Softwareontwikkeling', 'softwareontwikkeling'),
    (46, 'SPI', 'spi'),
    (47, 'SQLite', 'sqlite'),
    (48, 'Structured Data', 'structured-data'),
    (49, 'Template Toolkit', 'template-toolkit'),
    (50, 'Time-lapse', 'time-lapse'),
    (51, 'Troubleshooting', 'troubleshooting'),
    (52, 'UX', 'ux'),
    (53, 'Zuurdesem', 'zuurdesem'),
    (54, 'Powershell', 'powershell');

CREATE TEMP TABLE _taxonomy_articles (
    article_id INTEGER PRIMARY KEY,
    title TEXT NOT NULL
);
INSERT INTO _taxonomy_articles VALUES
    (1, 'Artikel 1'),
    (5, 'Eerste indruk'),
    (6, 'OAuth2 authenticatie met curl'),
    (8, 'Desem drogen'),
    (9, 'Editor en login'),
    (11, 'De looks zijn veranderd'),
    (12, 'Desem voorbereiden: zo maak je je zuurdesem starter weer actief'),
    (13, 'Reflectie: Can of Worms – Hoe kleine keuzes snel tot complexiteit leiden'),
    (14, 'PTL: Van het een komt het ander'),
    (15, 'PTL: ArduCam Voedingproblemen en ESP8266 beperkingen'),
    (16, 'PTL - Eindelijk beeld uit de ArduCam'),
    (17, 'PTL – Waarom de juiste hardware ertoe doet'),
    (18, 'Waarom ik als cloud‑first beheerder opnieuw ben gaan bouwen'),
    (20, 'De cloud als gelaagde omgeving'),
    (21, 'Van cloudmodel naar concrete keuzes'),
    (22, 'Bouwstenen voor een uitlegbare cloud'),
    (23, 'Omgaan met Kubernetes Secrets: Praktijk en valkuilen'),
    (24, 'Van MicroK8S naar k3s: de weg naar reproduceerbaarheid'),
    (25, 'Semantiek voor observability'),
    (26, 'Hoe ik Teams niet maak (en ze toch ontstaan)'),
    (27, 'Using Microsoft Graph from Perl'),
    (28, 'Van BilboWasHere tot JSON-LD'),
    (29, 'Observability, SQLite en de verkeerde verdachte'),
    (30, 'Nog even over SQLite'),
    (31, 'From Distribution Lists to a Rule Evaluation Engine'),
    (32, 'Why I moved from K3s to Talos'),
    (33, 'Measuring the Measurements — Where Does My Request Time Actually Go?'),
    (34, 'Render Once, Read Many — From 207 to 28 Milliseconds');

CREATE TEMP TABLE _taxonomy_preflight (
    keywords_ok INTEGER NOT NULL CONSTRAINT expected_old_keyword_snapshot CHECK (keywords_ok = 1),
    articles_ok INTEGER NOT NULL CONSTRAINT expected_active_article_snapshot CHECK (articles_ok = 1),
    category_ok INTEGER NOT NULL CONSTRAINT expected_ptl_category CHECK (category_ok = 1)
);

-- A failed preflight rolls back the transaction rather than removing new data.
INSERT OR ROLLBACK INTO _taxonomy_preflight
SELECT
    (SELECT COUNT(*) FROM keyword) = 54
        AND (SELECT COUNT(*) FROM keyword k
             JOIN _taxonomy_old_keywords e
               ON e.keyword_id = k.keyword_id AND e.title = k.title AND e.slug = k.slug
             WHERE k.abstract = '') = 54,
    (SELECT COUNT(*) FROM article WHERE deleted_at IS NULL) = 28
        AND (SELECT COUNT(*) FROM article a
             JOIN _taxonomy_articles e ON e.article_id = a.article_id AND e.title = a.title
             WHERE a.deleted_at IS NULL) = 28,
    EXISTS (SELECT 1 FROM category WHERE category_id = 5 AND title = 'PTL' AND slug = 'ptl');

CREATE TEMP TABLE _taxonomy_target (
    keyword_id INTEGER UNIQUE,
    title TEXT NOT NULL,
    slug TEXT PRIMARY KEY,
    abstract TEXT NOT NULL
);
INSERT INTO _taxonomy_target VALUES
    (9, 'Cloud Architecture', 'cloudarchitectuur', 'How do you build a cloud environment that is not only functional, but also understandable and manageable? Drawing on my professional experience and my own infrastructure, I explore the relationship between architectural principles and practical technical decisions.'),
    (NULL, 'Declarative Design', 'declarative-design', 'Describing what you want to achieve rather than prescribing how to achieve it. This design principle appears throughout my infrastructure, identity management and software development projects. These articles explore how declarative approaches help manage complexity and improve reproducibility.'),
    (24, 'Identity Management', 'identity', 'My experiences with identity management, provisioning and access management automation. Beyond the technical implementation, I focus on defining the desired state and reaching it in a reliable, predictable and understandable way.'),
    (27, 'Kubernetes', 'kubernetes', 'My experiences with building and managing Kubernetes clusters. From MicroK8s and k3s to Talos, with a particular focus on reproducibility, maintainability and the reasoning behind my technical choices.'),
    (33, 'Microsoft Graph', 'microsoft-graph', 'Microsoft Graph plays an important role in my work with Microsoft 365 automation. These articles describe how I use the API, from initial experiments to practical integrations and provisioning solutions.'),
    (39, 'MySite Performance', 'mysite-performance', 'An ongoing series about measuring and improving the performance of MySite. From questioning my initial assumptions and improving my measurements to optimizing server-side and client-side processing. The goal is to optimize where measurements show there is something to gain.'),
    (36, 'OAuth2', 'oauth2', 'OAuth 2.0 is a recurring topic in my projects, from obtaining access tokens with curl to integrating Microsoft Graph and implementing sign-in on MySite. These articles explore OAuth flows and their practical application in scripts and web applications.'),
    (37, 'Observability', 'observability', 'Measuring is knowing, but only if you understand what you are measuring. These articles explore how metrics and logging help me understand systems, challenge assumptions and make evidence-based decisions.'),
    (15, 'PTL', 'ptl', 'PTL stands for Perl Time Lapse. I wanted to create time-lapse videos of my sourdough as it rises, and thought: why not build the camera myself? This series follows the development of an ESP32-based time-lapse camera, including its Perl frontend.'),
    (40, 'Perl', 'perl', 'Perl has been my preferred programming language for many years. I use it for everything from system administration and automation to web application development. These articles offer a look at how I use Perl to solve practical problems.');

CREATE TEMP TABLE _taxonomy_links (
    articleid INTEGER NOT NULL,
    keyword_slug TEXT NOT NULL,
    PRIMARY KEY (articleid, keyword_slug)
);
INSERT INTO _taxonomy_links VALUES
    (1, 'perl'),
    (6, 'oauth2'),
    (6, 'microsoft-graph'),
    (9, 'oauth2'),
    (14, 'ptl'),
    (15, 'ptl'),
    (16, 'ptl'),
    (17, 'ptl'),
    (18, 'cloudarchitectuur'),
    (20, 'cloudarchitectuur'),
    (21, 'cloudarchitectuur'),
    (21, 'kubernetes'),
    (22, 'cloudarchitectuur'),
    (22, 'identity'),
    (23, 'kubernetes'),
    (24, 'kubernetes'),
    (24, 'declarative-design'),
    (25, 'observability'),
    (26, 'identity'),
    (26, 'microsoft-graph'),
    (26, 'declarative-design'),
    (27, 'perl'),
    (27, 'microsoft-graph'),
    (27, 'oauth2'),
    (29, 'observability'),
    (29, 'mysite-performance'),
    (29, 'perl'),
    (30, 'observability'),
    (30, 'mysite-performance'),
    (30, 'perl'),
    (31, 'identity'),
    (31, 'declarative-design'),
    (32, 'cloudarchitectuur'),
    (32, 'kubernetes'),
    (32, 'declarative-design'),
    (33, 'observability'),
    (33, 'mysite-performance'),
    (34, 'mysite-performance');

-- Category identity is unchanged, so the four PTL articles remain linked.
UPDATE OR ROLLBACK category
SET title = 'ESP32',
    slug = 'esp32',
    "desc" = 'Met de ESP32 kun je voor weinig geld verrassend veel zelf bouwen. In deze categorie beschrijf ik mijn experimenten en projecten met microcontrollers, sensoren en andere elektronica.

Daarbij gaat het niet alleen om programmeren, maar ook om hardware, voeding en de samenwerking tussen verschillende componenten. Wat werkt, wat werkt niet, en vooral: wat leer ik onderweg?',
    meta_title = 'ESP32 – Experimenten en eigen projecten',
    meta_description = 'Praktijkervaringen met ESP32, microcontrollers, sensoren, elektronica en firmware. Van experiment tot werkend project.'
WHERE category_id = 5;

-- Keep existing IDs and created timestamps for nine keywords; allocate the
-- ID for Declarative Design normally rather than assuming it will be 55.
UPDATE OR ROLLBACK keyword
SET (title, slug, abstract, abstract_html, abstract_render_version) = (
    SELECT t.title, t.slug, t.abstract, NULL, NULL
    FROM _taxonomy_target t
    WHERE t.keyword_id = keyword.keyword_id
)
WHERE keyword_id IN (SELECT keyword_id FROM _taxonomy_target WHERE keyword_id IS NOT NULL);

INSERT OR ROLLBACK INTO keyword (title, slug, abstract)
SELECT title, slug, abstract
FROM _taxonomy_target
WHERE keyword_id IS NULL;

-- Replace only active article assignments. For soft-deleted articles, retain
-- links to kept keywords and remove only links to keywords being deleted.
DELETE FROM article_keyword
WHERE articleid IN (SELECT article_id FROM _taxonomy_articles)
   OR keywordid NOT IN (
       SELECT k.keyword_id
       FROM keyword k JOIN _taxonomy_target t ON t.slug = k.slug
   );

INSERT OR ROLLBACK INTO article_keyword (articleid, keywordid)
SELECT l.articleid, k.keyword_id
FROM _taxonomy_links l JOIN keyword k ON k.slug = l.keyword_slug;

DELETE FROM keyword
WHERE slug NOT IN (SELECT slug FROM _taxonomy_target);

-- Do not commit a partial mapping.
CREATE TEMP TABLE _taxonomy_postflight (
    keywords_ok INTEGER NOT NULL CONSTRAINT expected_ten_keywords CHECK (keywords_ok = 1),
    links_ok INTEGER NOT NULL CONSTRAINT expected_38_active_links CHECK (links_ok = 1),
    category_ok INTEGER NOT NULL CONSTRAINT expected_esp32_category CHECK (category_ok = 1)
);
INSERT OR ROLLBACK INTO _taxonomy_postflight
SELECT
    (SELECT COUNT(*) FROM keyword) = 10
        AND (SELECT COUNT(*) FROM keyword k JOIN _taxonomy_target t
            ON t.slug = k.slug AND t.title = k.title AND t.abstract = k.abstract
            WHERE (t.keyword_id IS NULL OR t.keyword_id = k.keyword_id)
              AND k.abstract_html IS NULL AND k.abstract_render_version IS NULL) = 10,
    (SELECT COUNT(*) FROM article_keyword ak
            JOIN _taxonomy_articles a ON a.article_id = ak.articleid) = 38
        AND (SELECT COUNT(*) FROM article_keyword ak
            JOIN keyword k ON k.keyword_id = ak.keywordid
            JOIN _taxonomy_links l ON l.articleid = ak.articleid AND l.keyword_slug = k.slug) = 38,
    EXISTS (SELECT 1 FROM category WHERE category_id = 5 AND title = 'ESP32' AND slug = 'esp32');

DROP TABLE _taxonomy_postflight;
DROP TABLE _taxonomy_preflight;
DROP TABLE _taxonomy_links;
DROP TABLE _taxonomy_target;
DROP TABLE _taxonomy_articles;
DROP TABLE _taxonomy_old_keywords;

COMMIT;

-- Expected: ten keywords, 38 relationships for non-deleted articles.
SELECT k.title, COUNT(a.article_id) AS articles
FROM keyword k
LEFT JOIN article_keyword ak ON ak.keywordid = k.keyword_id
LEFT JOIN article a ON a.article_id = ak.articleid AND a.deleted_at IS NULL
GROUP BY k.keyword_id
ORDER BY articles DESC, k.title;
