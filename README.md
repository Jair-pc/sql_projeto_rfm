# Segmentação RFM com SQL · NTILE + CASE

Segmentação de **93 mil clientes** de e-commerce (**Olist**) em **SQL puro** —
usando `NTILE` sobre Recência, Frequência e Valor para classificar a base em
segmentos acionáveis: de **Campeões** a **Hibernando**.

## Resultado em uma linha
**Achado fortíssimo: 97% das pessoas compram UMA vez e somem.** O problema do
negócio não é aquisição — é **retenção**. Os Campeões (15 mil clientes) têm o
maior ticket (R$ 307); os "Em risco" (22 mil) são prioridade para reativação.

## O que tem aqui
| Arquivo | O que é |
|---|---|
| [`segmentacao_rfm.sql`](segmentacao_rfm.sql) | RFM completo: cálculo de R/F/M, pontuação com `NTILE(5)`, tradução em segmentos com `CASE`, e 2 bônus (top gastadores + perfil de recorrência). |

## Como executar
1. Baixe o dataset Olist e importe os CSVs:
   ```bash
   sqlite3 olist.db
   ```
   ```sql
   .mode csv
   .import olist_orders_dataset.csv          orders
   .import olist_customers_dataset.csv       customers
   .import olist_order_payments_dataset.csv  payments

   .read segmentacao_rfm.sql
   ```

## Os 6 segmentos
| Segmento | Critério | O que fazer |
|---|---|---|
| **Campeões** | R≥4 e F≥4 | Programa VIP / fidelidade |
| **Fiéis** | R≥3 e F≥3 | Manter relacionamento |
| **Em risco** | R≤2 e F≥3 | **Reativar urgente** |
| **Novos / Promissores** | R≥4 e F≤2 | Onboarding, segunda compra |
| **Hibernando / Perdidos** | R≤2 e F≤2 | Avaliar custo × benefício |
| **Atenção** | demais | Monitorar |

## Conceitos SQL exercitados
**CTE** (`WITH`) encadeadas · `JOIN` múltiplos · funções de data
(`julianday` para diferença em dias) · **`NTILE(5) OVER`** (quintis) ·
`CASE WHEN ... THEN` para regras de negócio · agregação após classificação.

## Fonte dos dados
- Dataset: [Brazilian E-commerce Public Dataset by Olist (Kaggle)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)

## Autor
**Jair Pereira da Silva Júnior** — Data Analyst
[GitHub](https://github.com/Jair-pc) · [LinkedIn](https://www.linkedin.com/in/jairengdados/)
