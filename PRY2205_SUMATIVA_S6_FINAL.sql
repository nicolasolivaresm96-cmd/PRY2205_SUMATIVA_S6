-- PRY2205 - Sumativa 2 - Semana 6
-- Ejecutar con el usuario PRY2205_S6 sobre el esquema recien poblado.
-- No repetir el INSERT si el resumen ya contiene los registros.

-- CASO 1: Reporteria de clientes

SELECT
    TO_CHAR(c.numrun, 'FM999G999G999',
        'NLS_NUMERIC_CHARACTERS = '',.''')
        || '-' || UPPER(c.dvrun) AS "RUN Cliente",

    INITCAP(TRIM(c.pnombre || ' ' || c.appaterno
        || ' ' || c.apmaterno)) AS "Nombre Cliente",

    TO_CHAR(c.fecha_inscripcion, 'MM-YYYY')
        AS "Fecha Inscripcion",

    CASE
        WHEN c.cod_region IN (1, 2, 3, 4, 15)
            THEN 'Norte'
        WHEN c.cod_region IN (5, 6, 7, 8, 13, 16)
            THEN 'Centro'
        WHEN c.cod_region IN (9, 10, 11, 12, 14)
            THEN 'Sur'
        ELSE 'Sin Clasificar'
    END AS "Zona Cliente",

    tp.nombre_tipo_cliente AS "Tipo Cliente",

    (
        SELECT COUNT(*)
        FROM transaccion_tarjeta_cliente t
        WHERE t.nro_tarjeta = tc.nro_tarjeta
        AND EXTRACT(YEAR FROM t.fecha_transaccion) =
            EXTRACT(YEAR FROM SYSDATE) - 1
    ) AS "Transacciones",

    tc.nro_tarjeta AS "Numero Tarjeta",

    TO_CHAR(tc.cupo_compra, 'FM$999G999G999G999',
        'NLS_NUMERIC_CHARACTERS = '',.''')
        AS "Cupo Compra",

    TO_CHAR(tc.cupo_disp_compra, 'FM$999G999G999G999',
        'NLS_NUMERIC_CHARACTERS = '',.''')
        AS "Cupo Disponible",

    ROUND(tc.cupo_disp_compra /
        NULLIF(tc.cupo_compra, 0) * 100)
        || '%' AS "Disponibilidad %"

FROM cliente c

JOIN tarjeta_cliente tc
    ON c.numrun = tc.numrun

JOIN tipo_cliente tp
    ON c.cod_tipo_cliente = tp.cod_tipo_cliente

WHERE tc.nro_tarjeta IN (
    SELECT nro_tarjeta
    FROM transaccion_tarjeta_cliente
    WHERE EXTRACT(YEAR FROM fecha_transaccion) =
          EXTRACT(YEAR FROM SYSDATE) - 1
    GROUP BY nro_tarjeta
    HAVING COUNT(*) >= &cantidad_minima

    INTERSECT

    SELECT nro_tarjeta
    FROM transaccion_tarjeta_cliente
    WHERE cod_tptran_tarjeta IN (102, 103)
    AND EXTRACT(YEAR FROM fecha_transaccion) =
        EXTRACT(YEAR FROM SYSDATE) - 1
)

ORDER BY
    "Transacciones" DESC,
    "Zona Cliente" ASC,
    "Nombre Cliente" ASC;

-- CASO 2: Resumen de Compra

INSERT INTO resumen_compra_avance_puntos (
    run_cliente,
    nombre_cliente,
    monto_compras_avances,
    categorizacion_cliente,
    puntos
)
SELECT
    TO_CHAR(c.numrun, 'FM999G999G999',
        'NLS_NUMERIC_CHARACTERS = '',.''')
        || '-' || LOWER(c.dvrun) AS run_cliente,

    INITCAP(TRIM(c.pnombre || ' ' ||
        NVL(c.snombre || ' ', '') ||
        c.appaterno || ' ' ||
        c.apmaterno)) AS nombre_cliente,

    TO_CHAR(NVL(SUM(t.monto_transaccion), 0),
        'FM$999G999G999G999',
        'NLS_NUMERIC_CHARACTERS = '',.''')
        AS monto_compras_avances,

    CASE
        WHEN NVL(SUM(t.monto_transaccion), 0) <= 99999
            THEN 'SIN CATEGORIA'
        WHEN SUM(t.monto_transaccion) <= 1000000
            THEN 'BRONCE'
        WHEN SUM(t.monto_transaccion) <= 4000000
            THEN 'PLATA'
        WHEN SUM(t.monto_transaccion) <= 8000000
            THEN 'SILVER'
        WHEN SUM(t.monto_transaccion) <= 15000000
            THEN 'GOLD'
        ELSE 'PLATINUM'
    END AS categorizacion_cliente,

    0 AS puntos

FROM cliente c

JOIN tarjeta_cliente tc
    ON c.numrun = tc.numrun

LEFT JOIN transaccion_tarjeta_cliente t
    ON tc.nro_tarjeta = t.nro_tarjeta
    AND EXTRACT(YEAR FROM t.fecha_transaccion) =
        EXTRACT(YEAR FROM SYSDATE) - 1

WHERE EXTRACT(YEAR FROM c.fecha_inscripcion)
    BETWEEN EXTRACT(YEAR FROM SYSDATE) - 10
    AND EXTRACT(YEAR FROM SYSDATE) - 1

GROUP BY
    c.numrun,
    c.dvrun,
    c.pnombre,
    c.snombre,
    c.appaterno,
    c.apmaterno;
    
    -- Verificacion del Caso 2

SELECT *
FROM resumen_compra_avance_puntos
ORDER BY nombre_cliente ASC;


-- CASO 3: Calculo de puntos

UPDATE resumen_compra_avance_puntos r
SET puntos = (
    SELECT ROUND(
        NVL(SUM(t.monto_transaccion), 0) / 10000 * 250
    )
    FROM cliente c
    JOIN tarjeta_cliente tc
        ON c.numrun = tc.numrun
    JOIN transaccion_tarjeta_cliente t
        ON tc.nro_tarjeta = t.nro_tarjeta
    WHERE TO_CHAR(c.numrun, 'FM999G999G999',
        'NLS_NUMERIC_CHARACTERS = '',.''')
        || '-' || LOWER(c.dvrun) = r.run_cliente
    AND EXTRACT(YEAR FROM t.fecha_transaccion) =
        EXTRACT(YEAR FROM SYSDATE) - 1
)
WHERE r.categorizacion_cliente <> 'SIN CATEGORIA'
AND EXISTS (
    SELECT 1
    FROM cliente c
    JOIN tarjeta_cliente tc
        ON c.numrun = tc.numrun
    WHERE TO_CHAR(c.numrun, 'FM999G999G999',
        'NLS_NUMERIC_CHARACTERS = '',.''')
        || '-' || LOWER(c.dvrun) = r.run_cliente
    AND tc.cupo_compra >= 1000000
);

-- Verificacion del Caso 3

SELECT *
FROM resumen_compra_avance_puntos
ORDER BY nombre_cliente ASC;

COMMIT;
