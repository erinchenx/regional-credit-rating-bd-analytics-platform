-- models/marts/mart_v_city_credit_overview.sql
-- ============================================================
-- 【Marts · View】v_city_credit_overview
-- 城市信用概览（省内财力排名、评级×级别主体分布）

-- 包含字段：
--  省份 | 城市 | 城市财力_亿元 | 省内财力排名 | 省内城市总数 | 
--  城市主体总数 | 主体评级 | 该评级主体数 | 城投行政级别 | 细分主体数

-- 依赖：int_v_issuer_enriched（Intermediate）
-- 用途：城市信用概览（城市财力省内排名、城市×评级×行政级别主体分布），
--       与平台城市维度的主体分布分析内容等价，BI 中按省份筛选即可复现
-- ============================================================

CREATE OR REPLACE VIEW v_city_credit_overview AS
WITH

    -- Step 1：全量读取（不做省份/条件筛选）
    filtered AS (
        SELECT *
        FROM int_v_issuer_enriched
    ),

    -- Step 2：城市财力排名（按省份分区计算）
    city_rank AS (
        SELECT
            省份,
            城市,
            城市财力_亿元,
            DENSE_RANK() OVER (
                PARTITION BY 省份
                ORDER BY 城市财力_亿元 DESC NULLS LAST
            ) AS 省内财力排名,
            COUNT(*) OVER (PARTITION BY 省份) AS 省内城市总数
        FROM filtered
        GROUP BY 省份, 城市, 城市财力_亿元
    ),

    -- Step 3：城市 × 评级 汇总（按省份、城市汇总）
    rating_summary AS (
        SELECT
            省份,
            城市,
            主体评级,
            SUM(COUNT(*)) OVER (PARTITION BY 省份, 城市) AS 城市主体总数,
            COUNT(*) AS 该评级主体数
        FROM filtered
        GROUP BY 省份, 城市, 主体评级
    ),

    -- Step 4：城市 × 评级 × 行政级别 明细
    detail AS (
        SELECT
            省份,
            城市,
            主体评级,
            城投行政级别,
            COUNT(*) AS 细分主体数
        FROM filtered
        GROUP BY 省份, 城市, 主体评级, 城投行政级别
    )

    -- Step 5：四表关联（按省份、城市关联）
    SELECT
        d.省份,
        d.城市,
        r.城市财力_亿元,
        r.省内财力排名,
        r.省内城市总数,
        rs.城市主体总数,
        d.主体评级,
        rs.该评级主体数,
        d.城投行政级别,
        d.细分主体数
    FROM detail d
    JOIN city_rank r     ON d.省份 = r.省份 AND d.城市 = r.城市
    JOIN rating_summary rs ON d.省份 = rs.省份 AND d.城市 = rs.城市 AND d.主体评级 = rs.主体评级
    ORDER BY d.省份, r.省内财力排名, d.主体评级 DESC, d.城投行政级别;