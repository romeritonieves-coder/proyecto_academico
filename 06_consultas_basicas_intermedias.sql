-- ============================================================================
-- 06_consultas_basicas_intermedias.sql
-- Bloque 1: 15 Consultas SQL básicas
-- Bloque 2: 20 Consultas SQL intermedias
-- PostgreSQL 16 - Esquema: academico
-- ============================================================================

SET TIME ZONE 'America/Bogota';
SET search_path TO academico, public;

-- ============================================================================
-- BLOQUE 1: CONSULTAS SQL BÁSICAS
-- ============================================================================

\echo '=== 1.1 Todos los registros de estudiantes ==='
-- Explicación: Consulta completa de la tabla estudiantes ordenada por id.
SELECT *
FROM academico.estudiantes
ORDER BY id;

\echo '=== 1.2 Nombre, apellido y correo de todos los docentes ==='
-- Explicación: Proyección de columnas específicas de docentes.
SELECT nombres, apellidos, correo
FROM academico.docentes
ORDER BY apellidos, nombres;

\echo '=== 1.3 Estudiantes activos ordenados por apellido y nombre ==='
-- Explicación: Filtro por estado activo con ordenamiento compuesto ascendente.
SELECT id, documento, apellidos, nombres, correo, programa_id
FROM academico.estudiantes
WHERE estado = 'activo'
ORDER BY apellidos ASC, nombres ASC;

\echo '=== 1.4 Estudiantes sin correo registrado ==='
-- Explicación: Uso de IS NULL para detectar valores faltantes en correo.
SELECT id, documento, nombres, apellidos, programa_id
FROM academico.estudiantes
WHERE correo IS NULL
ORDER BY id;

\echo '=== 1.5 Programas cuyo nombre contenga una palabra sin distinguir mayúsculas ==='
-- Explicación: Uso de ILIKE (propio de PostgreSQL) para búsqueda insensible a mayúsculas.
-- Parámetro de prueba: 'sistemas'
SELECT id, nombre, estado, sede_id
FROM academico.programas
WHERE nombre ILIKE '%sistemas%'
ORDER BY nombre;

\echo '=== 1.6 Sedes en orden alfabético por ciudad y nombre ==='
-- Explicación: Ordenamiento por dos columnas de texto.
SELECT id, ciudad, nombre, estado
FROM academico.sedes
ORDER BY ciudad ASC, nombre ASC;

\echo '=== 1.7 Cursos entre dos cantidades de créditos (incluidos los extremos) ==='
-- Explicación: BETWEEN incluye ambos límites (3 y 4 créditos).
SELECT id, codigo, nombre, creditos, estado
FROM academico.cursos
WHERE creditos BETWEEN 3 AND 4
ORDER BY creditos, codigo;

\echo '=== 1.8 Cursos cuyo código pertenezca a una lista de tres códigos ==='
-- Explicación: Operador IN para evaluar pertenencia a un conjunto explícito.
SELECT id, codigo, nombre, creditos
FROM academico.cursos
WHERE codigo IN ('BD-101', 'MAT-103', 'IA-401')
ORDER BY codigo;

\echo '=== 1.9 Docentes vinculados durante un intervalo de fechas ==='
-- Explicación: Filtro de rango inclusivo sobre fecha_vinculacion (2021 a 2023).
SELECT id, documento, nombres, apellidos, fecha_vinculacion, estado
FROM academico.docentes
WHERE fecha_vinculacion BETWEEN DATE '2021-01-01' AND DATE '2023-12-31'
ORDER BY fecha_vinculacion;

\echo '=== 1.10 Estudiantes de un programa identificado por clave primaria ==='
-- Explicación: Filtro por clave foránea programa_id = 1.
SELECT id, documento, nombres, apellidos, estado
FROM academico.estudiantes
WHERE programa_id = 1
ORDER BY apellidos, nombres;

\echo '=== 1.11 Períodos que se encuentren abiertos ==='
-- Explicación: Filtro directo por estado = 'abierto'.
SELECT id, nombre, fecha_inicio, fecha_fin, estado
FROM academico.periodos
WHERE estado = 'abierto'
ORDER BY fecha_inicio;

\echo '=== 1.12 Grupos abiertos con cupo igual o superior a un valor indicado ==='
-- Explicación: Operador lógico AND combinando estado y comparación numérica (>= 4).
SELECT id, codigo, curso_id, periodo_id, sede_id, cupo, estado
FROM academico.grupos
WHERE estado = 'abierto'
  AND cupo >= 4
ORDER BY cupo DESC, id;

\echo '=== 1.13 Ciudades diferentes en las que existen sedes ==='
-- Explicación: DISTINCT elimina ciudades repetidas (Bucaramanga aparece en dos sedes).
SELECT DISTINCT ciudad
FROM academico.sedes
ORDER BY ciudad;

\echo '=== 1.14 Matrículas en un rango de fechas (estudiante, grupo y estado) ==='
-- Explicación: Rango de fechas inclusivo sobre fecha_matricula::date.
-- Por regla general del examen, se excluyen matrículas canceladas salvo indicación contraria.
SELECT id, estudiante_id, grupo_id, fecha_matricula, estado
FROM academico.matriculas
WHERE fecha_matricula::date BETWEEN DATE '2026-08-05' AND DATE '2026-08-08'
  AND estado <> 'cancelada'
ORDER BY fecha_matricula;

\echo '=== 1.15 Cinco cursos con más créditos usando código como desempate ==='
-- Explicación: ORDER BY compuesto con LIMIT 5 para desempate determinístico por código.
SELECT id, codigo, nombre, creditos
FROM academico.cursos
ORDER BY creditos DESC, codigo ASC
LIMIT 5;

-- ============================================================================
-- BLOQUE 2: CONSULTAS SQL INTERMEDIAS
-- ============================================================================

\echo '=== 2.1 Cada estudiante con su programa y sede ==='
-- Explicación: INNER JOIN encadenado estudiantes -> programas -> sedes.
SELECT
    e.id AS estudiante_id,
    e.documento,
    e.nombres || ' ' || e.apellidos AS estudiante,
    p.nombre AS programa,
    s.nombre AS sede,
    s.ciudad
FROM academico.estudiantes e
JOIN academico.programas p ON p.id = e.programa_id
JOIN academico.sedes s     ON s.id = p.sede_id
ORDER BY e.apellidos, e.nombres;

\echo '=== 2.2 Grupos con nombre de curso y docente (incluye grupos sin docente) ==='
-- Explicación: LEFT JOIN hacia docentes para preservar grupos con docente_id NULL.
SELECT
    g.id AS grupo_id,
    g.codigo AS codigo_grupo,
    c.nombre AS curso,
    COALESCE(d.nombres || ' ' || d.apellidos, 'Sin docente asignado') AS docente,
    g.estado
FROM academico.grupos g
JOIN academico.cursos c        ON c.id = g.curso_id
LEFT JOIN academico.docentes d ON d.id = g.docente_id
ORDER BY g.id;

\echo '=== 2.3 Cursos que pertenecen a cada programa ==='
-- Explicación: Resolución de relación N:M mediante la tabla intermedia programa_cursos.
SELECT
    p.id AS programa_id,
    p.nombre AS programa,
    c.codigo AS codigo_curso,
    c.nombre AS curso,
    c.creditos
FROM academico.programas p
JOIN academico.programa_cursos pc ON pc.programa_id = p.id
JOIN academico.cursos c           ON c.id = pc.curso_id
ORDER BY p.nombre, c.codigo;

\echo '=== 2.4 Matrículas confirmadas con estudiante, curso, grupo y período ==='
-- Explicación: Combinación múltiple filtrando exclusivamente matrículas confirmadas.
SELECT
    m.id AS matricula_id,
    e.nombres || ' ' || e.apellidos AS estudiante,
    c.codigo || ' - ' || c.nombre AS curso,
    g.codigo AS grupo,
    pe.nombre AS periodo,
    m.fecha_matricula
FROM academico.matriculas m
JOIN academico.estudiantes e ON e.id = m.estudiante_id
JOIN academico.grupos g      ON g.id = m.grupo_id
JOIN academico.cursos c      ON c.id = g.curso_id
JOIN academico.periodos pe   ON pe.id = g.periodo_id
WHERE m.estado = 'confirmada'
ORDER BY pe.fecha_inicio, c.codigo, g.codigo, e.apellidos;

\echo '=== 2.5 Cantidad de estudiantes por programa (incluidos programas sin estudiantes) ==='
-- Explicación: LEFT JOIN + COUNT(e.id) para devolver 0 en programas sin estudiantes.
SELECT
    p.id AS programa_id,
    p.nombre AS programa,
    COUNT(e.id) AS total_estudiantes
FROM academico.programas p
LEFT JOIN academico.estudiantes e ON e.programa_id = p.id
GROUP BY p.id, p.nombre
ORDER BY total_estudiantes DESC, p.nombre;

\echo '=== 2.6 Programas con más de N estudiantes activos ==='
-- Explicación: Filtro de activos en JOIN/WHERE y restricción agregada con HAVING (> 2).
SELECT
    p.id AS programa_id,
    p.nombre AS programa,
    COUNT(e.id) AS estudiantes_activos
FROM academico.programas p
JOIN academico.estudiantes e
    ON e.programa_id = p.id
   AND e.estado = 'activo'
GROUP BY p.id, p.nombre
HAVING COUNT(e.id) > 2
ORDER BY estudiantes_activos DESC, p.nombre;

\echo '=== 2.7 Grupos ofrecidos por cada curso (incluidos cursos sin grupos) ==='
-- Explicación: LEFT JOIN hacia grupos contando g.id para reflejar 0 en cursos no ofertados.
SELECT
    c.id AS curso_id,
    c.codigo,
    c.nombre,
    COUNT(g.id) AS total_grupos
FROM academico.cursos c
LEFT JOIN academico.grupos g ON g.curso_id = c.id
GROUP BY c.id, c.codigo, c.nombre
ORDER BY total_grupos DESC, c.codigo;

\echo '=== 2.8 Docentes y cantidad de grupos en un período indicado (incluye docentes sin grupos) ==='
-- Explicación: El filtro de período (periodo_id = 3 -> '2026-2') va en el ON del LEFT JOIN
-- para no descartar a los docentes sin grupos en ese período.
SELECT
    d.id AS docente_id,
    d.nombres || ' ' || d.apellidos AS docente,
    d.estado,
    COUNT(g.id) AS grupos_en_periodo
FROM academico.docentes d
LEFT JOIN academico.grupos g
    ON g.docente_id = d.id
   AND g.periodo_id = 3
GROUP BY d.id, d.nombres, d.apellidos, d.estado
ORDER BY grupos_en_periodo DESC, d.apellidos;

\echo '=== 2.9 Cantidad de matrículas confirmadas por grupo (incluye grupos sin confirmadas) ==='
-- Explicación: LEFT JOIN filtrando m.estado = 'confirmada' dentro de la cláusula ON.
SELECT
    g.id AS grupo_id,
    pe.nombre AS periodo,
    c.codigo AS curso,
    g.codigo AS grupo,
    COUNT(m.id) AS matriculas_confirmadas
FROM academico.grupos g
JOIN academico.cursos c   ON c.id = g.curso_id
JOIN academico.periodos pe ON pe.id = g.periodo_id
LEFT JOIN academico.matriculas m
    ON m.grupo_id = g.id
   AND m.estado = 'confirmada'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo
ORDER BY g.id;

\echo '=== 2.10 Grupos cuya ocupación confirmada es igual a su cupo ==='
-- Explicación: HAVING compara el conteo de matrículas confirmadas contra g.cupo.
SELECT
    g.id AS grupo_id,
    pe.nombre AS periodo,
    c.codigo AS curso,
    g.codigo AS grupo,
    g.cupo,
    COUNT(m.id) AS matriculas_confirmadas
FROM academico.grupos g
JOIN academico.cursos c   ON c.id = g.curso_id
JOIN academico.periodos pe ON pe.id = g.periodo_id
LEFT JOIN academico.matriculas m
    ON m.grupo_id = g.id
   AND m.estado = 'confirmada'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo, g.cupo
HAVING COUNT(m.id) = g.cupo
ORDER BY g.id;

\echo '=== 2.11 Estudiantes sin matrículas confirmadas en un período indicado ==='
-- Explicación: Antijoin mediante NOT EXISTS para el período 3 ('2026-2').
SELECT
    e.id AS estudiante_id,
    e.documento,
    e.nombres || ' ' || e.apellidos AS estudiante,
    e.estado
FROM academico.estudiantes e
WHERE NOT EXISTS (
    SELECT 1
    FROM academico.matriculas m
    JOIN academico.grupos g ON g.id = m.grupo_id
    WHERE m.estudiante_id = e.id
      AND m.estado = 'confirmada'
      AND g.periodo_id = 3
)
ORDER BY e.apellidos, e.nombres;

\echo '=== 2.12 Cursos que no han sido ofertados en ningún grupo ==='
-- Explicación: LEFT JOIN filtrando filas sin coincidencia en grupos (g.id IS NULL).
SELECT
    c.id AS curso_id,
    c.codigo,
    c.nombre,
    c.creditos
FROM academico.cursos c
LEFT JOIN academico.grupos g ON g.curso_id = c.id
WHERE g.id IS NULL
ORDER BY c.codigo;

\echo '=== 2.13 Matrículas pendientes, confirmadas y canceladas por período en columnas ==='
-- Explicación: Agregación condicional con CASE WHEN incluyendo períodos sin matrículas.
SELECT
    pe.id AS periodo_id,
    pe.nombre AS periodo,
    COUNT(CASE WHEN m.estado = 'pendiente'  THEN 1 END) AS pendientes,
    COUNT(CASE WHEN m.estado = 'confirmada' THEN 1 END) AS confirmadas,
    COUNT(CASE WHEN m.estado = 'cancelada'  THEN 1 END) AS canceladas
FROM academico.periodos pe
LEFT JOIN academico.grupos g     ON g.periodo_id = pe.id
LEFT JOIN academico.matriculas m ON m.grupo_id = g.id
GROUP BY pe.id, pe.nombre, pe.fecha_inicio
ORDER BY pe.fecha_inicio;

\echo '=== 2.14 Grupos con cupo, matrículas confirmadas y cupos disponibles ==='
-- Explicación: Cálculo directo de cupos disponibles = cupo - confirmadas.
SELECT
    g.id AS grupo_id,
    pe.nombre AS periodo,
    c.codigo AS curso,
    g.codigo AS grupo,
    g.cupo,
    COUNT(m.id) AS matriculas_confirmadas,
    g.cupo - COUNT(m.id) AS cupos_disponibles
FROM academico.grupos g
JOIN academico.cursos c   ON c.id = g.curso_id
JOIN academico.periodos pe ON pe.id = g.periodo_id
LEFT JOIN academico.matriculas m
    ON m.grupo_id = g.id
   AND m.estado = 'confirmada'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo, g.cupo
ORDER BY g.id;

\echo '=== 2.15 Cantidad de actividades activas y suma de pesos por grupo ==='
-- Explicación: LEFT JOIN filtrando actividades activas y COALESCE para mostrar 0.00 en grupos sin actividades.
SELECT
    g.id AS grupo_id,
    pe.nombre AS periodo,
    c.codigo AS curso,
    g.codigo AS grupo,
    COUNT(a.id) AS actividades_activas,
    COALESCE(SUM(a.peso), 0.00) AS suma_pesos
FROM academico.grupos g
JOIN academico.cursos c   ON c.id = g.curso_id
JOIN academico.periodos pe ON pe.id = g.periodo_id
LEFT JOIN academico.actividades a
    ON a.grupo_id = g.id
   AND a.estado = 'activa'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo
ORDER BY g.id;

\echo '=== 2.16 Actividades de un grupo con cantidad de calificaciones registradas ==='
-- Explicación: LEFT JOIN hacia calificaciones para el grupo 6 ('BD-G1' en 2026-2).
SELECT
    a.id AS actividad_id,
    a.nombre AS actividad,
    a.fecha,
    a.peso,
    a.estado,
    COUNT(ca.id) AS calificaciones_registradas
FROM academico.actividades a
LEFT JOIN academico.calificaciones ca ON ca.actividad_id = a.id
WHERE a.grupo_id = 6
GROUP BY a.id, a.nombre, a.fecha, a.peso, a.estado
ORDER BY a.fecha, a.id;

\echo '=== 2.17 Sedes que no tengan programas activos ==='
-- Explicación: NOT EXISTS detecta tanto sedes sin programas como sedes con solo programas inactivos.
SELECT
    s.id AS sede_id,
    s.nombre AS sede,
    s.ciudad,
    s.estado
FROM academico.sedes s
WHERE NOT EXISTS (
    SELECT 1
    FROM academico.programas p
    WHERE p.sede_id = s.id
      AND p.estado = 'activo'
)
ORDER BY s.id;

\echo '=== 2.18 Programas y estudiantes distintos por sede (sin duplicados por JOIN) ==='
-- Explicación: COUNT(DISTINCT ...) evita que la cardinalidad 1:N de estudiantes multiplique el conteo de programas.
SELECT
    s.id AS sede_id,
    s.nombre AS sede,
    s.ciudad,
    COUNT(DISTINCT p.id) AS total_programas,
    COUNT(DISTINCT e.id) AS total_estudiantes
FROM academico.sedes s
LEFT JOIN academico.programas p   ON p.sede_id = s.id
LEFT JOIN academico.estudiantes e ON e.programa_id = p.id
GROUP BY s.id, s.nombre, s.ciudad
ORDER BY s.id;

\echo '=== 2.19 Grupos en los que se haya matriculado un estudiante indicado y estado ==='
-- Explicación: Consulta para estudiante_id = 6; por regla general del examen se excluyen matrículas canceladas.
SELECT
    e.nombres || ' ' || e.apellidos AS estudiante,
    pe.nombre AS periodo,
    c.codigo AS curso_codigo,
    c.nombre AS curso,
    g.codigo AS grupo,
    m.estado AS estado_matricula,
    m.fecha_matricula
FROM academico.matriculas m
JOIN academico.estudiantes e ON e.id = m.estudiante_id
JOIN academico.grupos g      ON g.id = m.grupo_id
JOIN academico.cursos c      ON c.id = g.curso_id
JOIN academico.periodos pe   ON pe.id = g.periodo_id
WHERE m.estudiante_id = 6
  AND m.estado <> 'cancelada'
ORDER BY pe.fecha_inicio, c.codigo;

\echo '=== 2.20 Cursos que pertenecen a más de un programa ==='
-- Explicación: Agrupación sobre programa_cursos con HAVING COUNT > 1.
SELECT
    c.id AS curso_id,
    c.codigo,
    c.nombre,
    COUNT(pc.programa_id) AS cantidad_programas
FROM academico.cursos c
JOIN academico.programa_cursos pc ON pc.curso_id = c.id
GROUP BY c.id, c.codigo, c.nombre
HAVING COUNT(pc.programa_id) > 1
ORDER BY cantidad_programas DESC, c.codigo;