-- ════════════════════════════════════════════════════════════════════════════
--  SEGMENTAÇÃO RFM DE CLIENTES · NTILE + CASE
--  Autor       : Jair Pereira da Silva Júnior
--  Dataset     : Brazilian E-commerce Public Dataset by Olist (Kaggle)
--                https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
--  Banco       : SQLite (também roda em PostgreSQL com pequenos ajustes)
--  Pergunta    : Quem são meus melhores clientes? Quem está prestes a abandonar?
--
--  O que é RFM?
--    R · Recência   → quanto tempo desde a última compra
--    F · Frequência → quantos pedidos no total
--    M · Monetário  → quanto gastou no total
--    Atribuímos uma nota de 1 a 5 em cada eixo (NTILE) e combinamos em
--    segmentos com NOMES de negócio (Campeões, Fiéis, Em risco, ...).
--
--  Fluxo
--    1. Setup        — importa os CSVs Olist
--    2. RFM base     — calcula R, F, M por cliente único
--    3. NTILE        — pontuação 1–5 em cada eixo (quintis)
--    4. Segmentos    — CASE traduz combinações em nomes
--    5. Bônus        — top gastadores, perfil de recorrência
--
--  Conceitos exercitados
--    CTE (WITH), JOIN, GROUP BY, funções de data (julianday),
--    NTILE() OVER, CASE, agregação após classificação.
-- ════════════════════════════════════════════════════════════════════════════


-- ─────────────────────────────────────────────────────────────────────────────
-- 1 · SETUP — tabelas esperadas (importadas dos CSVs Olist)
-- ─────────────────────────────────────────────────────────────────────────────
-- orders, order_items (items), customers, payments


-- ─────────────────────────────────────────────────────────────────────────────
-- 2 · RFM BASE — uma linha por cliente único
-- ─────────────────────────────────────────────────────────────────────────────
-- customer_unique_id identifica a PESSOA (não o pedido).
-- "hoje" = data do pedido mais recente da base (não tem sentido usar a data atual).
WITH base AS (
  SELECT cu.customer_unique_id AS cid,
         julianday((SELECT MAX(order_purchase_timestamp) FROM orders))
            - julianday(MAX(o.order_purchase_timestamp))                     AS recencia,
         COUNT(DISTINCT o.order_id)                                          AS frequencia,
         ROUND(SUM(pay.payment_value), 2)                                    AS monetario
  FROM orders o
  JOIN customers cu  ON cu.customer_id = o.customer_id
  JOIN payments  pay ON pay.order_id   = o.order_id
  WHERE o.order_status = 'delivered'
  GROUP BY cu.customer_unique_id
)
SELECT * FROM base LIMIT 5;
-- exemplo:
--   cid                            | recencia | frequencia | monetario
--   00012a2ce6f8...                |   38.5   |     1      |   139.50
--   000161a058600d...              |  204.1   |     1      |    61.27
--   ...


-- ─────────────────────────────────────────────────────────────────────────────
-- 3 · NTILE — converte os 3 valores em notas de 1 a 5
-- ─────────────────────────────────────────────────────────────────────────────
-- NTILE(5) divide as linhas ordenadas em 5 grupos iguais (quintis).
-- Atenção à ORDEM:
--   • R: menor recência é MELHOR  → ORDER BY recencia DESC  (5 = mais recente)
--   • F: mais pedidos é MELHOR    → ORDER BY frequencia ASC (5 = mais frequente)
--   • M: mais dinheiro é MELHOR   → ORDER BY monetario  ASC (5 = mais valioso)
WITH base AS (
  SELECT cu.customer_unique_id AS cid,
         julianday((SELECT MAX(order_purchase_timestamp) FROM orders))
            - julianday(MAX(o.order_purchase_timestamp))         AS recencia,
         COUNT(DISTINCT o.order_id)                              AS frequencia,
         SUM(pay.payment_value)                                  AS monetario
  FROM orders o
  JOIN customers cu  ON cu.customer_id = o.customer_id
  JOIN payments  pay ON pay.order_id   = o.order_id
  WHERE o.order_status = 'delivered'
  GROUP BY cu.customer_unique_id
)
SELECT cid, recencia, frequencia, monetario,
       NTILE(5) OVER (ORDER BY recencia DESC) AS r,
       NTILE(5) OVER (ORDER BY frequencia ASC) AS f,
       NTILE(5) OVER (ORDER BY monetario ASC)  AS m
FROM base
LIMIT 5;


-- ─────────────────────────────────────────────────────────────────────────────
-- 4 · SEGMENTOS — CASE traduz R+F em nomes de negócio  ★ PRINCIPAL
-- ─────────────────────────────────────────────────────────────────────────────
WITH base AS (
  SELECT cu.customer_unique_id AS cid,
         julianday((SELECT MAX(order_purchase_timestamp) FROM orders))
            - julianday(MAX(o.order_purchase_timestamp)) AS recencia,
         COUNT(DISTINCT o.order_id)                      AS frequencia,
         SUM(pay.payment_value)                          AS monetario
  FROM orders o
  JOIN customers cu  ON cu.customer_id = o.customer_id
  JOIN payments  pay ON pay.order_id   = o.order_id
  WHERE o.order_status = 'delivered'
  GROUP BY cu.customer_unique_id
),
scored AS (
  SELECT cid, recencia, frequencia, monetario,
         NTILE(5) OVER (ORDER BY recencia DESC)  AS r,
         NTILE(5) OVER (ORDER BY frequencia ASC) AS f,
         NTILE(5) OVER (ORDER BY monetario ASC)  AS m
  FROM base
)
SELECT CASE
         WHEN r >= 4 AND f >= 4 THEN 'Campeões'
         WHEN r >= 3 AND f >= 3 THEN 'Fiéis'
         WHEN r >= 4 AND f <= 2 THEN 'Novos / Promissores'
         WHEN r <= 2 AND f >= 3 THEN 'Em risco'
         WHEN r <= 2 AND f <= 2 THEN 'Hibernando / Perdidos'
         ELSE                        'Atenção'
       END                              AS segmento,
       COUNT(*)                         AS clientes,
       ROUND(AVG(monetario), 0)         AS ticket_medio
FROM scored
GROUP BY segmento
ORDER BY clientes DESC;
-- ┌───────────────────────┬──────────┬──────────────┐
-- │ segmento              │ clientes │ ticket_medio │
-- ├───────────────────────┼──────────┼──────────────┤
-- │ Em risco              │  21.947  │  R$ 242      │  ← maior grupo, ticket alto
-- │ Fiéis                 │  18.730  │  R$ 178      │
-- │ Hibernando / Perdidos │  15.397  │  R$  56      │
-- │ Campeões              │  15.336  │  R$ 307      │  ← maior ticket médio
-- │ Novos / Promissores   │  14.401  │  R$  55      │
-- │ Atenção               │   7.546  │  R$  55      │
-- └───────────────────────┴──────────┴──────────────┘
-- Total: ~93,4 mil clientes únicos segmentados.
-- Ação por segmento:
--   Campeões → programa de fidelidade / VIP
--   Em risco → campanha de reativação URGENTE
--   Hibernando → talvez deixar ir (custo de aquisição < custo de manter)
--   Novos → onboarding e segunda compra


-- ─────────────────────────────────────────────────────────────────────────────
-- 5 · ANÁLISES BÔNUS
-- ─────────────────────────────────────────────────────────────────────────────

-- 5.1 Top 5 maiores gastadores da base toda
WITH base AS (
  SELECT cu.customer_unique_id AS cid,
         COUNT(DISTINCT o.order_id)        AS pedidos,
         ROUND(SUM(pay.payment_value), 0)  AS gasto_total
  FROM orders o
  JOIN customers cu  ON cu.customer_id = o.customer_id
  JOIN payments  pay ON pay.order_id   = o.order_id
  WHERE o.order_status = 'delivered'
  GROUP BY cu.customer_unique_id
)
SELECT substr(cid, 1, 16) || '...' AS cliente,
       pedidos,
       gasto_total
FROM base
ORDER BY gasto_total DESC
LIMIT 5;
-- ┌─────────────────────┬─────────┬─────────────┐
-- │ cliente             │ pedidos │ gasto_total │
-- ├─────────────────────┼─────────┼─────────────┤
-- │ 0a0a92112bd4c708... │    1    │  R$ 13.664  │  ← 1 compra de R$ 13,6 mil (B2B)
-- │ da122df9eeddfedc... │    2    │  R$  7.572  │
-- │ 763c8b1c9c68a022... │    1    │  R$  7.275  │
-- │ dc4802a71eae9be1... │    1    │  R$  6.929  │
-- │ 459bef486812aa25... │    1    │  R$  6.922  │
-- └─────────────────────┴─────────┴─────────────┘
-- Observação: os 5 maiores gastadores compraram só 1 ou 2 vezes — são valor
-- raro/B2B, não fidelidade. RFM coloca eles como "Em risco" (recência alta).

-- 5.2 Perfil de recorrência da base — só 3% volta a comprar
WITH base AS (
  SELECT cu.customer_unique_id AS cid,
         COUNT(DISTINCT o.order_id) AS pedidos
  FROM orders o
  JOIN customers cu ON cu.customer_id = o.customer_id
  WHERE o.order_status = 'delivered'
  GROUP BY cu.customer_unique_id
)
SELECT COUNT(*)                                                          AS total_clientes,
       ROUND(AVG(pedidos), 2)                                            AS media_pedidos,
       SUM(CASE WHEN pedidos = 1 THEN 1 ELSE 0 END)                      AS unicompra,
       ROUND(100.0 * SUM(CASE WHEN pedidos > 1 THEN 1 ELSE 0 END)
                   / COUNT(*), 1)                                        AS pct_recorrente
FROM base;
-- ┌─────────────────┬───────────────┬───────────┬─────────────────┐
-- │ total_clientes  │ media_pedidos │ unicompra │ pct_recorrente  │
-- ├─────────────────┼───────────────┼───────────┼─────────────────┤
-- │      93.358     │     1,03      │   90.557  │      3,0%       │
-- └─────────────────┴───────────────┴───────────┴─────────────────┘
-- Achado fortíssimo: 97% das pessoas compram UMA vez e somem.
-- Implicação: o problema do negócio NÃO é aquisição (que está funcionando) —
-- é RETENÇÃO. Vale focar em segunda compra antes de gastar mais em ads.


-- ════════════════════════════════════════════════════════════════════════════
--  CONCLUSÕES
--    • RFM com NTILE traduz números em ações: "Em risco" vira "reativar".
--    • A base tem 93k clientes e SÓ 3% voltam — problema é retenção, não aquisição.
--    • Os "Campeões" têm o maior ticket (R$ 307); merecem programa VIP.
--    • Top gastadores são compras únicas grandes (perfil B2B) — não fidelidade.
-- ════════════════════════════════════════════════════════════════════════════
