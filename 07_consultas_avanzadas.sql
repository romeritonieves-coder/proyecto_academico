-- ============================================================================
-- 07_consultas_avanzadas.sql
-- Bloque 3: 25 Consultas SQL avanzadas (CTE, ventanas, división relacional)
-- PostgreSQL 16 - Esquema: academico
-- ============================================================================

SET TIME ZONE 'America/Bogota';
SET search_path TO academico, public;

\echo '=== 3.1 Programa con más estudiantes activos (mostrando todos los empates) ==='
-- Explicación: RANK() asigna puesto 1 a todos los programas que empaten en el máximo.
WITH conteo_programas AS (
    SELECT
        p.id AS programa_id,
        p.nombre AS programa,
        COUNT(e.id) AS estudiantes_activos,
        RANK() OVER (ORDER BY COUNT(e.id) DESC) AS puesto
    FROM academico.programas p
    LEFT JOIN academico.estudiantes e
        ON e.programa_id = p.id
       AND e.estado = 'activo'
    GROUP BY p.id, p.nombre
)
SELECT programa_id, programa, estudiantes_activos
FROM conteo_programas
WHERE puesto = 1
ORDER BY programa;

\echo '=== 3.2 Grupos con ocupación confirmada superior al promedio de su período ==='
-- Explicación: Primero cuenta matrículas confirmadas por grupo y luego calcula
-- el promedio por período usando AVG() como función de ventana.
WITH ocupacion_grupo AS (
    SELECT
        g.id AS grupo_id,
        g.periodo_id,
        pe.nombre AS periodo,
        c.codigo AS curso,
        g.codigo AS grupo,
        g.cupo,
        COUNT(m.id) AS matriculas_confirmadas
    FROM academico.grupos g
    JOIN academico.periodos pe ON pe.id = g.periodo_id
    JOIN academico.cursos c    ON c.id = g.curso_id
    LEFT JOIN academico.matriculas m
        ON m.grupo_id = g.id
       AND m.estado = 'confirmada'
    GROUP BY g.id, g.periodo_id, pe.nombre, c.codigo, g.codigo, g.cupo
),
con_promedio AS (
    SELECT
        *,
        ROUND(AVG(matriculas_confirmadas) OVER (PARTITION BY periodo_id), 2) AS promedio_periodo
    FROM ocupacion_grupo
)
SELECT
    grupo_id, periodo, curso, grupo, cupo,
    matriculas_confirmadas, promedio_periodo
FROM con_promedio
WHERE matriculas_confirmadas > promedio_periodo
ORDER BY periodo, matriculas_confirmadas DESC, grupo_id;

\echo '=== 3.3 Estudiantes activos sin matrículas confirmadas en ningún período abierto ==='
-- Explicación: Filtra estudiantes activos y verifica con NOT EXISTS que no tengan
-- ninguna matrícula confirmada en grupos cuyo período esté en estado 'abierto'.
SELECT
    e.id AS estudiante_id,
    e.documento,
    e.nombres || ' ' || e.apellidos AS estudiante,
    p.nombre AS programa
FROM academico.estudiantes e
JOIN academico.programas p ON p.id = e.programa_id
WHERE e.estado = 'activo'
  AND NOT EXISTS (
      SELECT 1
      FROM academico.matriculas m
      JOIN academico.grupos g    ON g.id = m.grupo_id
      JOIN academico.periodos pe ON pe.id = g.periodo_id
      WHERE m.estudiante_id = e.id
        AND m.estado = 'confirmada'
        AND pe.estado = 'abierto'
  )
ORDER BY e.apellidos, e.nombres;

\echo '=== 3.4 Docentes que orientan grupos en todas las sedes con grupos abiertos ==='
-- Explicación: División relacional sobre grupos abiertos; incluye validación
-- COUNT(*) > 0 para no devolver docentes si no existieran sedes con grupos abiertos.
WITH sedes_con_grupos_abiertos AS (
    SELECT DISTINCT sede_id
    FROM academico.grupos
    WHERE estado = 'abierto'
)
SELECT
    d.id AS docente_id,
    d.nombres || ' ' || d.apellidos AS docente,
    COUNT(DISTINCT g.sede_id) AS sedes_cubiertas
FROM academico.docentes d
JOIN academico.grupos g
    ON g.docente_id = d.id
   AND g.estado = 'abierto'
   AND g.sede_id IN (SELECT sede_id FROM sedes_con_grupos_abiertos)
GROUP BY d.id, d.nombres, d.apellidos
HAVING (SELECT COUNT(*) FROM sedes_con_grupos_abiertos) > 0
   AND COUNT(DISTINCT g.sede_id) = (SELECT COUNT(*) FROM sedes_con_grupos_abiertos)
ORDER BY d.apellidos, d.nombres;

\echo '=== 3.5 Cursos ofertados en todos los períodos cerrados ==='
-- Explicación: División relacional sobre períodos cerrados; protege contra conjunto vacío.
WITH periodos_cerrados AS (
    SELECT id AS periodo_id
    FROM academico.periodos
    WHERE estado = 'cerrado'
)
SELECT
    c.id AS curso_id,
    c.codigo,
    c.nombre,
    COUNT(DISTINCT g.periodo_id) AS periodos_cerrados_ofertados
FROM academico.cursos c
JOIN academico.grupos g
    ON g.curso_id = c.id
   AND g.periodo_id IN (SELECT periodo_id FROM periodos_cerrados)
GROUP BY c.id, c.codigo, c.nombre
HAVING (SELECT COUNT(*) FROM periodos_cerrados) > 0
   AND COUNT(DISTINCT g.periodo_id) = (SELECT COUNT(*) FROM periodos_cerrados)
ORDER BY c.codigo;

\echo '=== 3.6 Estudiantes distintos con al menos una matrícula confirmada por período y programa ==='
-- Explicación: COUNT(DISTINCT m.estudiante_id) evita contar varias veces al mismo
-- estudiante cuando matricula múltiples cursos en el mismo período.
SELECT
    pe.nombre AS periodo,
    p.nombre AS programa,
    COUNT(DISTINCT m.estudiante_id) AS estudiantes_distintos_confirmados
FROM academico.matriculas m
JOIN academico.estudiantes e ON e.id = m.estudiante_id
JOIN academico.programas p   ON p.id = e.programa_id
JOIN academico.grupos g      ON g.id = m.grupo_id
JOIN academico.periodos pe   ON pe.id = g.periodo_id
WHERE m.estado = 'confirmada'
GROUP BY pe.id, pe.nombre, pe.fecha_inicio, p.id, p.nombre
ORDER BY pe.fecha_inicio, p.nombre;

\echo '=== 3.7 Matrículas pendientes, confirmadas y canceladas por programa en columnas ==='
-- Explicación: LEFT JOIN desde programas para incluir programas sin matrículas.
SELECT
    p.id AS programa_id,
    p.nombre AS programa,
    COUNT(CASE WHEN m.estado = 'pendiente'  THEN 1 END) AS pendientes,
    COUNT(CASE WHEN m.estado = 'confirmada' THEN 1 END) AS confirmadas,
    COUNT(CASE WHEN m.estado = 'cancelada'  THEN 1 END) AS canceladas
FROM academico.programas p
LEFT JOIN academico.estudiantes e ON e.programa_id = p.id
LEFT JOIN academico.matriculas m  ON m.estudiante_id = e.id
GROUP BY p.id, p.nombre
ORDER BY p.id;

\echo '=== 3.8 Porcentaje de ocupación y cupos disponibles por grupo ==='
-- Explicación: Porcentaje = (matrículas confirmadas / cupo) * 100.
SELECT
    g.id AS grupo_id,
    pe.nombre AS periodo,
    c.codigo AS curso,
    g.codigo AS grupo,
    g.cupo,
    COUNT(m.id) AS confirmadas,
    g.cupo - COUNT(m.id) AS cupos_disponibles,
    ROUND((COUNT(m.id)::NUMERIC / g.cupo) * 100, 2) AS porcentaje_ocupacion
FROM academico.grupos g
JOIN academico.periodos pe ON pe.id = g.periodo_id
JOIN academico.cursos c    ON c.id = g.curso_id
LEFT JOIN academico.matriculas m
    ON m.grupo_id = g.id
   AND m.estado = 'confirmada'
GROUP BY g.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, g.cupo
ORDER BY pe.fecha_inicio, porcentaje_ocupacion DESC, g.id;

\echo '=== 3.9 Grupo con mayor porcentaje de ocupación en cada período (con empates) ==='
-- Explicación: RANK() particionado por periodo_id muestra todos los empates en el tope.
WITH ocupacion AS (
    SELECT
        g.id AS grupo_id,
        g.periodo_id,
        pe.nombre AS periodo,
        pe.fecha_inicio,
        c.codigo AS curso,
        g.codigo AS grupo,
        g.cupo,
        COUNT(m.id) AS confirmadas,
        ROUND((COUNT(m.id)::NUMERIC / g.cupo) * 100, 2) AS porcentaje_ocupacion
    FROM academico.grupos g
    JOIN academico.periodos pe ON pe.id = g.periodo_id
    JOIN academico.cursos c    ON c.id = g.curso_id
    LEFT JOIN academico.matriculas m
        ON m.grupo_id = g.id
       AND m.estado = 'confirmada'
    GROUP BY g.id, g.periodo_id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, g.cupo
),
ranking AS (
    SELECT
        *,
        RANK() OVER (PARTITION BY periodo_id ORDER BY porcentaje_ocupacion DESC) AS puesto
    FROM ocupacion
)
SELECT
    periodo, grupo_id, curso, grupo, cupo, confirmadas, porcentaje_ocupacion
FROM ranking
WHERE puesto = 1
ORDER BY fecha_inicio, grupo_id;

\echo '=== 3.10 Nota final ponderada de cada matrícula confirmada según reglas ==='
-- Explicación: Solo calcula nota final si el grupo tiene actividades activas
-- que suman exactamente 100% y todas tienen calificación registrada; si no, NULL.
SELECT
    m.id AS matricula_id,
    pe.nombre AS periodo,
    c.codigo AS curso,
    g.codigo AS grupo,
    e.nombres || ' ' || e.apellidos AS estudiante,
    COALESCE(SUM(a.peso), 0.00) AS suma_pesos_activos,
    COUNT(a.id) AS actividades_activas,
    COUNT(ca.id) AS actividades_calificadas,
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
GROUP BY m.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, e.nombres, e.apellidos
ORDER BY pe.fecha_inicio, c.codigo, g.codigo, e.apellidos;

\echo '=== 3.11 Grupos cuyo promedio de notas finales completas es inferior al promedio de su período ==='
-- Explicación: Considera únicamente matrículas confirmadas con nota final completa
-- y compara el promedio del grupo contra el promedio global de notas completas del período.
WITH notas_completas AS (
    SELECT
        m.id AS matricula_id,
        g.id AS grupo_id,
        g.periodo_id,
        pe.nombre AS periodo,
        pe.fecha_inicio,
        c.codigo AS curso,
        g.codigo AS grupo,
        CASE
            WHEN COUNT(a.id) > 0
             AND COALESCE(SUM(a.peso), 0) = 100
             AND COUNT(ca.id) = COUNT(a.id)
            THEN ROUND(SUM(ca.nota * a.peso / 100.0), 2)
            ELSE NULL
        END AS nota_final
    FROM academico.matriculas m
    JOIN academico.grupos g    ON g.id = m.grupo_id
    JOIN academico.cursos c    ON c.id = g.curso_id
    JOIN academico.periodos pe ON pe.id = g.periodo_id
    LEFT JOIN academico.actividades a
        ON a.grupo_id = g.id
       AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca
        ON ca.matricula_id = m.id
       AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
    GROUP BY m.id, g.id, g.periodo_id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo
),
prom_periodo AS (
    SELECT
        periodo_id,
        ROUND(AVG(nota_final), 2) AS promedio_periodo
    FROM notas_completas
    WHERE nota_final IS NOT NULL
    GROUP BY periodo_id
),
prom_grupo AS (
    SELECT
        grupo_id, periodo_id, periodo, fecha_inicio, curso, grupo,
        ROUND(AVG(nota_final), 2) AS promedio_grupo,
        COUNT(nota_final) AS notas_completas_grupo
    FROM notas_completas
    WHERE nota_final IS NOT NULL
    GROUP BY grupo_id, periodo_id, periodo, fecha_inicio, curso, grupo
)
SELECT
    pg.periodo, pg.grupo_id, pg.curso, pg.grupo,
    pg.notas_completas_grupo, pg.promedio_grupo, pp.promedio_periodo
FROM prom_grupo pg
JOIN prom_periodo pp ON pp.periodo_id = pg.periodo_id
WHERE pg.promedio_grupo < pp.promedio_periodo
ORDER BY pg.fecha_inicio, pg.promedio_grupo;

\echo '=== 3.12 Clasificación de cada matrícula confirmada según su nota final ==='
-- Explicación: Clasifica como aprobada (>= 3.0), reprobada (< 3.0) o sin información completa (NULL).
WITH notas AS (
    SELECT
        m.id AS matricula_id,
        pe.nombre AS periodo,
        pe.fecha_inicio,
        c.codigo AS curso,
        g.codigo AS grupo,
        e.nombres || ' ' || e.apellidos AS estudiante,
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
    GROUP BY m.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, e.nombres, e.apellidos
)
SELECT
    matricula_id, periodo, curso, grupo, estudiante, nota_final,
    CASE
        WHEN nota_final IS NULL THEN 'sin información completa'
        WHEN nota_final >= 3.0  THEN 'aprobada'
        ELSE 'reprobada'
    END AS clasificacion
FROM notas
ORDER BY fecha_inicio, curso, grupo, estudiante;

\echo '=== 3.13 Ranking de estudiantes por nota final dentro de cada grupo (con empates, sin incompletas) ==='
-- Explicación: RANK() particionado por grupo asigna el mismo puesto a notas iguales.
WITH notas AS (
    SELECT
        m.id AS matricula_id,
        g.id AS grupo_id,
        pe.nombre AS periodo,
        pe.fecha_inicio,
        c.codigo AS curso,
        g.codigo AS grupo,
        e.nombres || ' ' || e.apellidos AS estudiante,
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
    GROUP BY m.id, g.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, e.nombres, e.apellidos
)
SELECT
    periodo, grupo_id, curso, grupo, estudiante, nota_final,
    RANK() OVER (PARTITION BY grupo_id ORDER BY nota_final DESC) AS puesto_grupo
FROM notas
WHERE nota_final IS NOT NULL
ORDER BY fecha_inicio, grupo_id, puesto_grupo, estudiante;

\echo '=== 3.14 Nota final completa de cada estudiante y diferencia frente al promedio del grupo ==='
-- Explicación: AVG(nota_final) OVER (PARTITION BY grupo_id) calcula el promedio del grupo sin colapsar filas.
WITH notas AS (
    SELECT
        m.id AS matricula_id,
        g.id AS grupo_id,
        pe.nombre AS periodo,
        pe.fecha_inicio,
        c.codigo AS curso,
        g.codigo AS grupo,
        e.nombres || ' ' || e.apellidos AS estudiante,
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
    GROUP BY m.id, g.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, e.nombres, e.apellidos
)
SELECT
    periodo, grupo_id, curso, grupo, estudiante, nota_final,
    ROUND(AVG(nota_final) OVER (PARTITION BY grupo_id), 2) AS promedio_grupo,
    ROUND(nota_final - AVG(nota_final) OVER (PARTITION BY grupo_id), 2) AS diferencia_vs_promedio
FROM notas
WHERE nota_final IS NOT NULL
ORDER BY fecha_inicio, grupo_id, nota_final DESC, estudiante;

\echo '=== 3.15 Acumulado de matrículas confirmadas por grupo y fecha (agrupando misma fecha primero) ==='
-- Explicación: El CTE agrupa primero por (grupo_id, fecha_matricula::date) para
-- evitar saltos duplicados en fechas con múltiples matrículas, y luego acumula con SUM() OVER.
WITH diarias AS (
    SELECT
        g.id AS grupo_id,
        pe.nombre AS periodo,
        c.codigo AS curso,
        g.codigo AS grupo,
        m.fecha_matricula::date AS fecha_dia,
        COUNT(*) AS matriculas_dia
    FROM academico.matriculas m
    JOIN academico.grupos g    ON g.id = m.grupo_id
    JOIN academico.cursos c    ON c.id = g.curso_id
    JOIN academico.periodos pe ON pe.id = g.periodo_id
    WHERE m.estado = 'confirmada'
    GROUP BY g.id, pe.nombre, c.codigo, g.codigo, m.fecha_matricula::date
)
SELECT
    grupo_id, periodo, curso, grupo, fecha_dia, matriculas_dia,
    SUM(matriculas_dia) OVER (
        PARTITION BY grupo_id
        ORDER BY fecha_dia
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS acumulado_confirmadas
FROM diarias
ORDER BY grupo_id, fecha_dia;

\echo '=== 3.16 Pares de estudiantes distintos del mismo programa con matrícula confirmada en el mismo grupo ==='
-- Explicación: Autocombinación con e1.id < e2.id para eliminar pares repetidos/espejo y autopares.
SELECT
    pe.nombre AS periodo,
    g.id AS grupo_id,
    c.codigo AS curso,
    g.codigo AS grupo,
    p.nombre AS programa,
    e1.nombres || ' ' || e1.apellidos AS estudiante_1,
    e2.nombres || ' ' || e2.apellidos AS estudiante_2
FROM academico.matriculas m1
JOIN academico.matriculas m2
    ON m1.grupo_id = m2.grupo_id
   AND m1.estudiante_id < m2.estudiante_id
   AND m1.estado = 'confirmada'
   AND m2.estado = 'confirmada'
JOIN academico.estudiantes e1 ON e1.id = m1.estudiante_id
JOIN academico.estudiantes e2 ON e2.id = m2.estudiante_id
JOIN academico.programas p    ON p.id = e1.programa_id
JOIN academico.grupos g       ON g.id = m1.grupo_id
JOIN academico.cursos c       ON c.id = g.curso_id
JOIN academico.periodos pe    ON pe.id = g.periodo_id
WHERE e1.programa_id = e2.programa_id
ORDER BY pe.fecha_inicio, g.id, estudiante_1, estudiante_2;

\echo '=== 3.17 Docentes con más grupos que el promedio por docente activo en un período (incluye docentes sin grupos) ==='
-- Explicación: Parámetro de prueba: periodo_id = 3 ('2026-2').
-- Incluye docentes activos con 0 grupos en el denominador del promedio.
WITH carga_docentes AS (
    SELECT
        d.id AS docente_id,
        d.nombres || ' ' || d.apellidos AS docente,
        COUNT(g.id) AS cantidad_grupos
    FROM academico.docentes d
    LEFT JOIN academico.grupos g
        ON g.docente_id = d.id
       AND g.periodo_id = 3
    WHERE d.estado = 'activo'
    GROUP BY d.id, d.nombres, d.apellidos
),
con_promedio AS (
    SELECT
        *,
        ROUND(AVG(cantidad_grupos) OVER (), 2) AS promedio_docentes_activos
    FROM carga_docentes
)
SELECT docente_id, docente, cantidad_grupos, promedio_docentes_activos
FROM con_promedio
WHERE cantidad_grupos > promedio_docentes_activos
ORDER BY cantidad_grupos DESC, docente;

\echo '=== 3.18 CTE de estudiantes activos por programa y selección de los que superan el promedio general ==='
-- Explicación: Calcula primero los activos por programa (incluyendo 0) y filtra los mayores al AVG global.
WITH activos_por_programa AS (
    SELECT
        p.id AS programa_id,
        p.nombre AS programa,
        COUNT(e.id) AS estudiantes_activos
    FROM academico.programas p
    LEFT JOIN academico.estudiantes e
        ON e.programa_id = p.id
       AND e.estado = 'activo'
    GROUP BY p.id, p.nombre
)
SELECT
    programa_id,
    programa,
    estudiantes_activos,
    ROUND((SELECT AVG(estudiantes_activos) FROM activos_por_programa), 2) AS promedio_general
FROM activos_por_programa
WHERE estudiantes_activos > (SELECT AVG(estudiantes_activos) FROM activos_por_programa)
ORDER BY estudiantes_activos DESC, programa;

\echo '=== 3.19 CTE independientes para consolidar estudiantes, cursos y grupos por programa sin multiplicar filas ==='
-- Explicación: Cada métrica se agrega en su propio CTE antes de hacer LEFT JOIN a programas.
WITH cte_estudiantes AS (
    SELECT programa_id, COUNT(*) AS total_estudiantes
    FROM academico.estudiantes
    GROUP BY programa_id
),
cte_cursos AS (
    SELECT programa_id, COUNT(*) AS total_cursos
    FROM academico.programa_cursos
    GROUP BY programa_id
),
cte_grupos AS (
    SELECT pc.programa_id, COUNT(DISTINCT g.id) AS total_grupos
    FROM academico.programa_cursos pc
    JOIN academico.grupos g ON g.curso_id = pc.curso_id
    GROUP BY pc.programa_id
)
SELECT
    p.id AS programa_id,
    p.nombre AS programa,
    COALESCE(ce.total_estudiantes, 0) AS total_estudiantes,
    COALESCE(cc.total_cursos, 0)      AS total_cursos,
    COALESCE(cg.total_grupos, 0)      AS total_grupos
FROM academico.programas p
LEFT JOIN cte_estudiantes ce ON ce.programa_id = p.id
LEFT JOIN cte_cursos cc      ON cc.programa_id = p.id
LEFT JOIN cte_grupos cg      ON cg.programa_id = p.id
ORDER BY p.id;

\echo '=== 3.20 Grupos cuyas actividades activas no suman 100% (incluidos grupos sin actividades activas) ==='
-- Explicación: LEFT JOIN filtrando activas y HAVING COALESCE(SUM(peso), 0) <> 100.
SELECT
    g.id AS grupo_id,
    pe.nombre AS periodo,
    c.codigo AS curso,
    g.codigo AS grupo,
    g.estado,
    COUNT(a.id) AS actividades_activas,
    COALESCE(SUM(a.peso), 0.00) AS suma_pesos_activos
FROM academico.grupos g
JOIN academico.periodos pe ON pe.id = g.periodo_id
JOIN academico.cursos c    ON c.id = g.curso_id
LEFT JOIN academico.actividades a
    ON a.grupo_id = g.id
   AND a.estado = 'activa'
GROUP BY g.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, g.estado
HAVING COALESCE(SUM(a.peso), 0) <> 100
ORDER BY pe.fecha_inicio, g.id;

\echo '=== 3.21 Calificación registrada más recientemente por cada grupo (con empates) ==='
-- Explicación: RANK() ordena por fecha_registro DESC dentro de cada grupo y conserva todos los empates.
WITH calif_ordenadas AS (
    SELECT
        g.id AS grupo_id,
        pe.nombre AS periodo,
        pe.fecha_inicio,
        c.codigo AS curso,
        g.codigo AS grupo,
        ca.id AS calificacion_id,
        e.nombres || ' ' || e.apellidos AS estudiante,
        a.nombre AS actividad,
        ca.nota,
        ca.fecha_registro,
        RANK() OVER (PARTITION BY g.id ORDER BY ca.fecha_registro DESC) AS puesto
    FROM academico.calificaciones ca
    JOIN academico.actividades a ON a.id = ca.actividad_id
    JOIN academico.matriculas m  ON m.id = ca.matricula_id
    JOIN academico.estudiantes e ON e.id = m.estudiante_id
    JOIN academico.grupos g      ON g.id = a.grupo_id
    JOIN academico.cursos c      ON c.id = g.curso_id
    JOIN academico.periodos pe   ON pe.id = g.periodo_id
)
SELECT
    periodo, grupo_id, curso, grupo, calificacion_id,
    estudiante, actividad, nota, fecha_registro
FROM calif_ordenadas
WHERE puesto = 1
ORDER BY fecha_inicio, grupo_id, calificacion_id;

\echo '=== 3.22 Matrículas confirmadas a las que les falta al menos una calificación de actividad activa ==='
-- Explicación: Cruza matrículas confirmadas con todas las actividades activas de su grupo
-- y selecciona aquellas sin fila en calificaciones, listando las actividades faltantes.
SELECT
    m.id AS matricula_id,
    pe.nombre AS periodo,
    c.codigo AS curso,
    g.codigo AS grupo,
    e.nombres || ' ' || e.apellidos AS estudiante,
    COUNT(a.id) AS cantidad_faltantes,
    STRING_AGG(a.nombre || ' (' || a.peso || '%)', ', ' ORDER BY a.fecha, a.id) AS actividades_faltantes
FROM academico.matriculas m
JOIN academico.estudiantes e ON e.id = m.estudiante_id
JOIN academico.grupos g      ON g.id = m.grupo_id
JOIN academico.cursos c      ON c.id = g.curso_id
JOIN academico.periodos pe   ON pe.id = g.periodo_id
JOIN academico.actividades a
    ON a.grupo_id = g.id
   AND a.estado = 'activa'
LEFT JOIN academico.calificaciones ca
    ON ca.matricula_id = m.id
   AND ca.actividad_id = a.id
WHERE m.estado = 'confirmada'
  AND ca.id IS NULL
GROUP BY m.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, e.nombres, e.apellidos
ORDER BY pe.fecha_inicio, c.codigo, g.codigo, estudiante;

\echo '=== 3.23 Informe académico consolidado por grupo (confirmados, completas, aprobados, reprobados, incompletas, tasa) ==='
-- Explicación: Tasa de aprobación usa solo notas finales completas; si no hay notas completas devuelve NULL.
WITH notas_por_matricula AS (
    SELECT
        m.id AS matricula_id,
        m.grupo_id,
        CASE
            WHEN COUNT(a.id) > 0
             AND COALESCE(SUM(a.peso), 0) = 100
             AND COUNT(ca.id) = COUNT(a.id)
            THEN ROUND(SUM(ca.nota * a.peso / 100.0), 2)
            ELSE NULL
        END AS nota_final
    FROM academico.matriculas m
    LEFT JOIN academico.actividades a
        ON a.grupo_id = m.grupo_id
       AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca
        ON ca.matricula_id = m.id
       AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
    GROUP BY m.id, m.grupo_id
)
SELECT
    g.id AS grupo_id,
    pe.nombre AS periodo,
    c.codigo AS curso,
    g.codigo AS grupo,
    COUNT(nm.matricula_id) AS estudiantes_confirmados,
    COUNT(nm.nota_final) AS notas_completas,
    COUNT(*) FILTER (WHERE nm.nota_final >= 3.0) AS aprobados,
    COUNT(*) FILTER (WHERE nm.nota_final < 3.0)  AS reprobados,
    COUNT(*) FILTER (WHERE nm.matricula_id IS NOT NULL AND nm.nota_final IS NULL) AS notas_incompletas,
    ROUND(
        COUNT(*) FILTER (WHERE nm.nota_final >= 3.0) * 100.0
        / NULLIF(COUNT(nm.nota_final), 0),
        2
    ) AS tasa_aprobacion_pct
FROM academico.grupos g
JOIN academico.periodos pe ON pe.id = g.periodo_id
JOIN academico.cursos c    ON c.id = g.curso_id
LEFT JOIN notas_por_matricula nm ON nm.grupo_id = g.id
GROUP BY g.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo
ORDER BY pe.fecha_inicio, g.id;

\echo '=== 3.24 Comparativa de tasa de aprobación por curso entre dos períodos (2025-1 vs 2025-2) ==='
-- Explicación: Compara período 1 ('2025-1') vs período 2 ('2025-2'), calcula diferencia
-- en puntos porcentuales e identifica explícitamente cursos sin datos comparables.
WITH notas_confirmadas AS (
    SELECT
        g.curso_id,
        g.periodo_id,
        m.id AS matricula_id,
        CASE
            WHEN COUNT(a.id) > 0
             AND COALESCE(SUM(a.peso), 0) = 100
             AND COUNT(ca.id) = COUNT(a.id)
            THEN ROUND(SUM(ca.nota * a.peso / 100.0), 2)
            ELSE NULL
        END AS nota_final
    FROM academico.matriculas m
    JOIN academico.grupos g ON g.id = m.grupo_id
    LEFT JOIN academico.actividades a
        ON a.grupo_id = g.id
       AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca
        ON ca.matricula_id = m.id
       AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
      AND g.periodo_id IN (1, 2)
    GROUP BY g.curso_id, g.periodo_id, m.id
),
tasas_por_curso_periodo AS (
    SELECT
        curso_id,
        periodo_id,
        ROUND(
            COUNT(*) FILTER (WHERE nota_final >= 3.0) * 100.0
            / NULLIF(COUNT(nota_final), 0),
            2
        ) AS tasa_aprobacion
    FROM notas_confirmadas
    GROUP BY curso_id, periodo_id
)
SELECT
    c.id AS curso_id,
    c.codigo,
    c.nombre AS curso,
    t1.tasa_aprobacion AS tasa_2025_1_pct,
    t2.tasa_aprobacion AS tasa_2025_2_pct,
    CASE
        WHEN t1.tasa_aprobacion IS NOT NULL AND t2.tasa_aprobacion IS NOT NULL
        THEN ROUND(t2.tasa_aprobacion - t1.tasa_aprobacion, 2)
        ELSE NULL
    END AS diferencia_pp,
    CASE
        WHEN t1.tasa_aprobacion IS NOT NULL AND t2.tasa_aprobacion IS NOT NULL
        THEN 'Comparable'
        ELSE 'Sin datos comparables'
    END AS estado_comparacion
FROM academico.cursos c
LEFT JOIN tasas_por_curso_periodo t1 ON t1.curso_id = c.id AND t1.periodo_id = 1
LEFT JOIN tasas_por_curso_periodo t2 ON t2.curso_id = c.id AND t2.periodo_id = 2
ORDER BY c.codigo;

\echo '=== 3.25 Vista consolidada por programa (estudiantes activos, cursos asociados, grupos ofertados) ==='
-- Explicación: Usa CTE independientes dentro de la vista para evitar duplicación de registros.
CREATE OR REPLACE VIEW academico.vw_consolidado_programas AS
WITH cte_activos AS (
    SELECT programa_id, COUNT(*) AS estudiantes_activos
    FROM academico.estudiantes
    WHERE estado = 'activo'
    GROUP BY programa_id
),
cte_cursos AS (
    SELECT programa_id, COUNT(*) AS cursos_asociados
    FROM academico.programa_cursos
    GROUP BY programa_id
),
cte_grupos AS (
    SELECT pc.programa_id, COUNT(DISTINCT g.id) AS grupos_ofertados
    FROM academico.programa_cursos pc
    JOIN academico.grupos g ON g.curso_id = pc.curso_id
    GROUP BY pc.programa_id
)
SELECT
    p.id AS programa_id,
    p.nombre AS programa,
    p.estado,
    COALESCE(ca.estudiantes_activos, 0) AS estudiantes_activos,
    COALESCE(cc.cursos_asociados, 0)    AS cursos_asociados,
    COALESCE(cg.grupos_ofertados, 0)    AS grupos_ofertados
FROM academico.programas p
LEFT JOIN cte_activos ca ON ca.programa_id = p.id
LEFT JOIN cte_cursos cc  ON cc.programa_id = p.id
LEFT JOIN cte_grupos cg  ON cg.programa_id = p.id;

-- Prueba de la vista 3.25
SELECT * FROM academico.vw_consolidado_programas ORDER BY programa_id;