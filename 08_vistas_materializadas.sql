-- ============================================================================
-- 08_vistas_materializadas.sql
-- Bloque 4: Vistas, vistas materializadas, REFRESH, índices y EXPLAIN
-- PostgreSQL 16 - Esquema: academico
-- ============================================================================

SET TIME ZONE 'America/Bogota';
SET search_path TO academico, public;

-- Garantizar estado inicial limpio del dato de prueba del ejercicio 4.7
DELETE FROM academico.calificaciones
WHERE matricula_id = 16 AND actividad_id = 13;

-- ============================================================================
-- 4.1 Vista vw_estudiantes_programas (estudiantes, programas y sedes)
-- ============================================================================
\echo '=== 4.1 Vista vw_estudiantes_programas ==='
CREATE OR REPLACE VIEW academico.vw_estudiantes_programas AS
SELECT
    e.id AS estudiante_id,
    e.documento,
    e.nombres,
    e.apellidos,
    e.correo,
    e.telefono,
    e.estado AS estado_estudiante,
    e.fecha_registro,
    p.id AS programa_id,
    p.nombre AS programa,
    p.estado AS estado_programa,
    s.id AS sede_id,
    s.nombre AS sede,
    s.ciudad
FROM academico.estudiantes e
JOIN academico.programas p ON p.id = e.programa_id
JOIN academico.sedes s     ON s.id = p.sede_id;

SELECT estudiante_id, documento, nombres, apellidos, programa, sede, ciudad
FROM academico.vw_estudiantes_programas
ORDER BY estudiante_id;

-- ============================================================================
-- 4.2 Vista de grupos con curso, período, sede y docente (incluye sin docente)
-- ============================================================================
\echo '=== 4.2 Vista vw_grupos_detalle ==='
CREATE OR REPLACE VIEW academico.vw_grupos_detalle AS
SELECT
    g.id AS grupo_id,
    g.codigo AS grupo_codigo,
    g.cupo,
    g.estado AS estado_grupo,
    c.id AS curso_id,
    c.codigo AS curso_codigo,
    c.nombre AS curso_nombre,
    c.creditos,
    pe.id AS periodo_id,
    pe.nombre AS periodo_nombre,
    pe.estado AS estado_periodo,
    s.id AS sede_id,
    s.nombre AS sede_nombre,
    s.ciudad AS sede_ciudad,
    d.id AS docente_id,
    COALESCE(d.nombres || ' ' || d.apellidos, 'Sin docente asignado') AS docente_nombre
FROM academico.grupos g
JOIN academico.cursos c        ON c.id = g.curso_id
JOIN academico.periodos pe     ON pe.id = g.periodo_id
JOIN academico.sedes s         ON s.id = g.sede_id
LEFT JOIN academico.docentes d ON d.id = g.docente_id;

SELECT grupo_id, periodo_nombre, curso_codigo, grupo_codigo, sede_nombre, docente_nombre, estado_grupo
FROM academico.vw_grupos_detalle
ORDER BY grupo_id;

-- ============================================================================
-- 4.3 Vista de cupo, matrículas confirmadas y cupos disponibles por grupo
-- ============================================================================
\echo '=== 4.3 Vista vw_grupos_cupos ==='
CREATE OR REPLACE VIEW academico.vw_grupos_cupos AS
SELECT
    g.id AS grupo_id,
    pe.nombre AS periodo,
    c.codigo AS curso_codigo,
    g.codigo AS grupo_codigo,
    g.cupo,
    COUNT(m.id) AS matriculas_confirmadas,
    g.cupo - COUNT(m.id) AS cupos_disponibles,
    ROUND((COUNT(m.id)::NUMERIC / g.cupo) * 100, 2) AS porcentaje_ocupacion
FROM academico.grupos g
JOIN academico.periodos pe ON pe.id = g.periodo_id
JOIN academico.cursos c    ON c.id = g.curso_id
LEFT JOIN academico.matriculas m
    ON m.grupo_id = g.id
   AND m.estado = 'confirmada'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo, g.cupo;

SELECT * FROM academico.vw_grupos_cupos ORDER BY grupo_id;

-- ============================================================================
-- 4.4 Vista de suma de pesos de actividades activas y si está completa (100%)
-- ============================================================================
\echo '=== 4.4 Vista vw_grupos_pesos_actividades ==='
CREATE OR REPLACE VIEW academico.vw_grupos_pesos_actividades AS
SELECT
    g.id AS grupo_id,
    pe.nombre AS periodo,
    c.codigo AS curso_codigo,
    g.codigo AS grupo_codigo,
    COUNT(a.id) AS actividades_activas,
    COALESCE(SUM(a.peso), 0.00) AS suma_pesos_activos,
    (COALESCE(SUM(a.peso), 0.00) = 100.00) AS distribucion_completa
FROM academico.grupos g
JOIN academico.periodos pe ON pe.id = g.periodo_id
JOIN academico.cursos c    ON c.id = g.curso_id
LEFT JOIN academico.actividades a
    ON a.grupo_id = g.id
   AND a.estado = 'activa'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo;

SELECT * FROM academico.vw_grupos_pesos_actividades ORDER BY grupo_id;

-- ============================================================================
-- 4.5 Vista con nota final y clasificación de cada matrícula confirmada
-- ============================================================================
\echo '=== 4.5 Vista vw_notas_finales_confirmadas ==='
CREATE OR REPLACE VIEW academico.vw_notas_finales_confirmadas AS
WITH calculo AS (
    SELECT
        m.id AS matricula_id,
        m.estudiante_id,
        e.documento,
        e.nombres || ' ' || e.apellidos AS estudiante,
        g.id AS grupo_id,
        pe.id AS periodo_id,
        pe.nombre AS periodo,
        c.codigo AS curso_codigo,
        g.codigo AS grupo_codigo,
        CASE
            WHEN COUNT(a.id) > 0
             AND COALESCE(SUM(a.peso), 0) = 100
             AND COUNT(ca.id) = COUNT(a.id)
            THEN ROUND(SUM(ca.nota * a.peso / 100.0), 2)
            ELSE NULL
        END AS nota_final
    FROM academico.matriculas m
    JOIN academico.estudiantes e ON e.id = m.estudiante_id
    JOIN academico.grupos g      ON g.id = m.grupo_id
    JOIN academico.cursos c      ON c.id = g.curso_id
    JOIN academico.periodos pe   ON pe.id = g.periodo_id
    LEFT JOIN academico.actividades a
        ON a.grupo_id = g.id
       AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca
        ON ca.matricula_id = m.id
       AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
    GROUP BY m.id, m.estudiante_id, e.documento, e.nombres, e.apellidos,
             g.id, pe.id, pe.nombre, c.codigo, g.codigo
)
SELECT
    matricula_id,
    estudiante_id,
    documento,
    estudiante,
    grupo_id,
    periodo_id,
    periodo,
    curso_codigo,
    grupo_codigo,
    nota_final,
    academico.fn_clasificar_nota_final(nota_final) AS clasificacion
FROM calculo;

SELECT matricula_id, periodo, curso_codigo, grupo_codigo, estudiante, nota_final, clasificacion
FROM academico.vw_notas_finales_confirmadas
ORDER BY periodo, curso_codigo, matricula_id;

-- ============================================================================
-- 4.6 Vista materializada con indicadores de ocupación y aprobación por grupo y período
-- ============================================================================
\echo '=== 4.6 Vista materializada mv_indicadores_grupo_periodo ==='
DROP MATERIALIZED VIEW IF EXISTS academico.mv_indicadores_grupo_periodo;

CREATE MATERIALIZED VIEW academico.mv_indicadores_grupo_periodo AS
SELECT
    g.id AS grupo_id,
    pe.id AS periodo_id,
    pe.nombre AS periodo,
    c.codigo AS curso_codigo,
    c.nombre AS curso_nombre,
    g.codigo AS grupo_codigo,
    g.estado AS estado_grupo,
    g.cupo,
    COUNT(n.matricula_id) AS matriculas_confirmadas,
    g.cupo - COUNT(n.matricula_id) AS cupos_disponibles,
    ROUND((COUNT(n.matricula_id)::NUMERIC / g.cupo) * 100, 2) AS porcentaje_ocupacion,
    COUNT(n.nota_final) AS notas_completas,
    COUNT(*) FILTER (WHERE n.clasificacion = 'aprobada') AS aprobados,
    COUNT(*) FILTER (WHERE n.clasificacion = 'reprobada') AS reprobados,
    COUNT(*) FILTER (WHERE n.clasificacion = 'sin información completa') AS notas_incompletas,
    ROUND(AVG(n.nota_final), 2) AS promedio_nota_final,
    ROUND(
        COUNT(*) FILTER (WHERE n.clasificacion = 'aprobada') * 100.0
        / NULLIF(COUNT(n.nota_final), 0),
        2
    ) AS tasa_aprobacion_pct
FROM academico.grupos g
JOIN academico.periodos pe ON pe.id = g.periodo_id
JOIN academico.cursos c    ON c.id = g.curso_id
LEFT JOIN academico.vw_notas_finales_confirmadas n
    ON n.grupo_id = g.id
GROUP BY g.id, pe.id, pe.nombre, c.codigo, c.nombre, g.codigo, g.estado, g.cupo
WITH DATA;

SELECT grupo_id, periodo, curso_codigo, grupo_codigo, matriculas_confirmadas,
       porcentaje_ocupacion, notas_completas, aprobados, notas_incompletas, tasa_aprobacion_pct
FROM academico.mv_indicadores_grupo_periodo
ORDER BY periodo_id, grupo_id;

-- ============================================================================
-- 4.7 Prueba antes y después de REFRESH MATERIALIZED VIEW
-- Explicación:
--   Se registra la calificación faltante (Examen Final = 4.00) de Felipe Fuentes
--   (matrícula 16, actividad 13) en el grupo 6 (2026-2 BD-G1).
--   - Antes del REFRESH: la vista materializada sigue mostrando los datos cacheados
--     en disco (3 notas completas, 2 aprobados, 1 incompleta, 66.67% aprobación),
--     mientras que la vista normal vw_notas_finales_confirmadas ya refleja el cambio.
--   - Después del REFRESH: la vista materializada recalcula y guarda el nuevo estado
--     (4 notas completas, 3 aprobados, 0 incompletas, 75.00% aprobación).
-- ============================================================================
\echo '=== 4.7a Estado inicial del grupo 6 en mv_indicadores_grupo_periodo ==='
SELECT grupo_id, periodo, grupo_codigo, notas_completas, aprobados, notas_incompletas,
       promedio_nota_final, tasa_aprobacion_pct
FROM academico.mv_indicadores_grupo_periodo
WHERE grupo_id = 6;

\echo '=== 4.7b Registrando calificación de prueba (matrícula 16, actividad 13, nota 4.00) ==='
CALL academico.sp_registrar_calificacion(16, 13, 4.00);

\echo '=== 4.7c ANTES de REFRESH (la vista materializada conserva la fotografía anterior) ==='
SELECT grupo_id, periodo, grupo_codigo, notas_completas, aprobados, notas_incompletas,
       promedio_nota_final, tasa_aprobacion_pct
FROM academico.mv_indicadores_grupo_periodo
WHERE grupo_id = 6;

\echo '=== 4.7d Ejecutando REFRESH MATERIALIZED VIEW ==='
REFRESH MATERIALIZED VIEW academico.mv_indicadores_grupo_periodo;

\echo '=== 4.7e DESPUÉS de REFRESH (ahora refleja 4 completas, 3 aprobados y 75.00%) ==='
SELECT grupo_id, periodo, grupo_codigo, notas_completas, aprobados, notas_incompletas,
       promedio_nota_final, tasa_aprobacion_pct
FROM academico.mv_indicadores_grupo_periodo
WHERE grupo_id = 6;

-- ============================================================================
-- 4.8 Índices sobre la vista materializada y análisis del plan con EXPLAIN
-- Explicación:
--   1) El índice UNIQUE compuesto (periodo_id, grupo_id) acelera filtros por período
--      y por (período, grupo), y además habilita REFRESH MATERIALIZED VIEW CONCURRENTLY
--      sin bloquear lecturas concurrentes.
--   2) El índice adicional sobre (grupo_id) cubre consultas que filtren solo por grupo.
--   3) Con los 13 registros de prueba, toda la vista cabe en 1 sola página de 8 KB;
--      por ello el optimizador de PostgreSQL elige Seq Scan (menor costo de E/S que
--      recorrer el índice B-Tree + heap fetch). Al forzar enable_seqscan = off en una
--      transacción de prueba, se comprueba que los índices son válidos y utilizables
--      cuando el volumen de grupos crezca.
-- ============================================================================
\echo '=== 4.8a Creación de índices y estadísticas (ANALYZE) ==='
CREATE UNIQUE INDEX idx_mv_indicadores_periodo_grupo
    ON academico.mv_indicadores_grupo_periodo (periodo_id, grupo_id);

CREATE INDEX idx_mv_indicadores_grupo
    ON academico.mv_indicadores_grupo_periodo (grupo_id);

ANALYZE academico.mv_indicadores_grupo_periodo;

\echo '=== 4.8b Prueba de REFRESH MATERIALIZED VIEW CONCURRENTLY (habilitado por el índice UNIQUE) ==='
-- Restauramos el dato de prueba de 4.7 y actualizamos de forma concurrente
DELETE FROM academico.calificaciones WHERE matricula_id = 16 AND actividad_id = 13;
REFRESH MATERIALIZED VIEW CONCURRENTLY academico.mv_indicadores_grupo_periodo;

\echo '=== 4.8c EXPLAIN ANALYZE con planificador por defecto (13 filas -> esperado Seq Scan) ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM academico.mv_indicadores_grupo_periodo
WHERE periodo_id = 3 AND grupo_id = 6;

\echo '=== 4.8d EXPLAIN ANALYZE filtrando solo por período ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM academico.mv_indicadores_grupo_periodo
WHERE periodo_id = 3;

\echo '=== 4.8e Verificación de usabilidad del índice (forzando enable_seqscan = off solo en la transacción) ==='
BEGIN;
SET LOCAL enable_seqscan = off;
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM academico.mv_indicadores_grupo_periodo
WHERE periodo_id = 3 AND grupo_id = 6;
ROLLBACK;