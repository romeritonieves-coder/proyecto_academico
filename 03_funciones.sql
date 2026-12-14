-- ============================================================================
-- 03_funciones.sql
-- Bloque 6: Funciones almacenadas (escalares y tabulares)
-- PostgreSQL 16 - Esquema: academico
-- ============================================================================

SET search_path TO academico, public;

-- ============================================================================
-- 6.1 Función escalar: número de estudiantes activos de un programa
-- ============================================================================
CREATE OR REPLACE FUNCTION academico.fn_estudiantes_activos_programa(
    p_programa_id INTEGER
)
RETURNS INTEGER
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_total INTEGER;
BEGIN
    SELECT COUNT(*)::INTEGER
    INTO v_total
    FROM academico.estudiantes
    WHERE programa_id = p_programa_id
      AND estado = 'activo';

    RETURN COALESCE(v_total, 0);
END;
$$;

-- ============================================================================
-- 6.2 Función escalar: cupos disponibles de un grupo
-- Regla: solo las matrículas confirmadas consumen cupo.
-- Retorna NULL si el grupo no existe.
-- ============================================================================
CREATE OR REPLACE FUNCTION academico.fn_cupos_disponibles_grupo(
    p_grupo_id INTEGER
)
RETURNS INTEGER
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_cupo        INTEGER;
    v_confirmadas INTEGER;
BEGIN
    SELECT cupo
    INTO v_cupo
    FROM academico.grupos
    WHERE id = p_grupo_id;

    IF v_cupo IS NULL THEN
        RETURN NULL;
    END IF;

    SELECT COUNT(*)::INTEGER
    INTO v_confirmadas
    FROM academico.matriculas
    WHERE grupo_id = p_grupo_id
      AND estado = 'confirmada';

    RETURN v_cupo - v_confirmadas;
END;
$$;

-- ============================================================================
-- 6.3 Función escalar booleana: indica si un estudiante tiene matrícula
--     confirmada en un grupo
-- ============================================================================
CREATE OR REPLACE FUNCTION academico.fn_tiene_matricula_confirmada(
    p_estudiante_id INTEGER,
    p_grupo_id      INTEGER
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM academico.matriculas
        WHERE estudiante_id = p_estudiante_id
          AND grupo_id = p_grupo_id
          AND estado = 'confirmada'
    );
END;
$$;

-- ============================================================================
-- 6.4 Función escalar: nombre completo de un docente
-- ============================================================================
CREATE OR REPLACE FUNCTION academico.fn_nombre_completo_docente(
    p_docente_id INTEGER
)
RETURNS TEXT
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_nombre_completo TEXT;
BEGIN
    IF p_docente_id IS NULL THEN
        RETURN NULL;
    END IF;

    SELECT TRIM(nombres || ' ' || apellidos)
    INTO v_nombre_completo
    FROM academico.docentes
    WHERE id = p_docente_id;

    RETURN v_nombre_completo;
END;
$$;

-- ============================================================================
-- 6.5 Función escalar: nota final ponderada de una matrícula
-- Reglas:
--   - Solo aplica a matrículas confirmadas.
--   - Las actividades activas del grupo deben sumar exactamente 100 %.
--   - Todas las actividades activas deben tener calificación registrada.
--   - Si no se cumple alguna condición, retorna NULL (sin información completa).
-- ============================================================================
CREATE OR REPLACE FUNCTION academico.fn_nota_final_matricula(
    p_matricula_id INTEGER
)
RETURNS NUMERIC(4, 2)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_grupo_id     INTEGER;
    v_estado_mat   VARCHAR(20);
    v_num_act      INTEGER;
    v_suma_pesos   NUMERIC(7, 2);
    v_num_calif    INTEGER;
    v_nota_final   NUMERIC(4, 2);
BEGIN
    SELECT grupo_id, estado
    INTO v_grupo_id, v_estado_mat
    FROM academico.matriculas
    WHERE id = p_matricula_id;

    IF v_grupo_id IS NULL OR v_estado_mat <> 'confirmada' THEN
        RETURN NULL;
    END IF;

    SELECT COUNT(*)::INTEGER, COALESCE(SUM(peso), 0)
    INTO v_num_act, v_suma_pesos
    FROM academico.actividades
    WHERE grupo_id = v_grupo_id
      AND estado = 'activa';

    IF v_num_act = 0 OR v_suma_pesos <> 100 THEN
        RETURN NULL;
    END IF;

    SELECT COUNT(*)::INTEGER,
           ROUND(SUM(c.nota * a.peso / 100.0), 2)
    INTO v_num_calif, v_nota_final
    FROM academico.calificaciones c
    JOIN academico.actividades a ON a.id = c.actividad_id
    WHERE c.matricula_id = p_matricula_id
      AND a.grupo_id = v_grupo_id
      AND a.estado = 'activa';

    IF v_num_calif <> v_num_act THEN
        RETURN NULL;
    END IF;

    RETURN v_nota_final;
END;
$$;

-- ============================================================================
-- 6.6 Función tabular: grupos de un período con curso, docente y ocupación
-- Incluye grupos sin docente y grupos sin matrículas confirmadas.
-- ============================================================================
CREATE OR REPLACE FUNCTION academico.fn_grupos_periodo_ocupacion(
    p_periodo_id INTEGER
)
RETURNS TABLE (
    grupo_id               INTEGER,
    codigo_grupo           VARCHAR(20),
    curso_codigo           VARCHAR(20),
    curso_nombre           VARCHAR(120),
    docente_nombre         TEXT,
    cupo                   INTEGER,
    matriculas_confirmadas BIGINT,
    cupos_disponibles      INTEGER,
    porcentaje_ocupacion   NUMERIC(5, 2),
    estado                 VARCHAR(20)
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    RETURN QUERY
    SELECT
        g.id AS grupo_id,
        g.codigo AS codigo_grupo,
        c.codigo AS curso_codigo,
        c.nombre AS curso_nombre,
        academico.fn_nombre_completo_docente(g.docente_id) AS docente_nombre,
        g.cupo,
        COUNT(m.id) AS matriculas_confirmadas,
        (g.cupo - COUNT(m.id))::INTEGER AS cupos_disponibles,
        ROUND((COUNT(m.id)::NUMERIC / g.cupo) * 100, 2) AS porcentaje_ocupacion,
        g.estado
    FROM academico.grupos g
    JOIN academico.cursos c
        ON c.id = g.curso_id
    LEFT JOIN academico.matriculas m
        ON m.grupo_id = g.id
       AND m.estado = 'confirmada'
    WHERE g.periodo_id = p_periodo_id
    GROUP BY g.id, g.codigo, c.codigo, c.nombre, g.docente_id, g.cupo, g.estado
    ORDER BY c.codigo, g.codigo;
END;
$$;

-- ============================================================================
-- 6.7 Función tabular: estudiantes con matrícula confirmada en un grupo y su nota final
-- ============================================================================
CREATE OR REPLACE FUNCTION academico.fn_estudiantes_notas_grupo(
    p_grupo_id INTEGER
)
RETURNS TABLE (
    matricula_id    INTEGER,
    estudiante_id   INTEGER,
    documento       VARCHAR(30),
    nombre_completo TEXT,
    nota_final      NUMERIC(4, 2)
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    RETURN QUERY
    SELECT
        m.id AS matricula_id,
        e.id AS estudiante_id,
        e.documento,
        TRIM(e.nombres || ' ' || e.apellidos) AS nombre_completo,
        academico.fn_nota_final_matricula(m.id) AS nota_final
    FROM academico.matriculas m
    JOIN academico.estudiantes e
        ON e.id = m.estudiante_id
    WHERE m.grupo_id = p_grupo_id
      AND m.estado = 'confirmada'
    ORDER BY e.apellidos, e.nombres;
END;
$$;

-- ============================================================================
-- 6.8 Función escalar: clasificar una nota final
-- Reglas: NULL -> 'sin información completa'; >= 3.0 -> 'aprobada'; < 3.0 -> 'reprobada'
-- ============================================================================
CREATE OR REPLACE FUNCTION academico.fn_clasificar_nota_final(
    p_nota NUMERIC
)
RETURNS VARCHAR(30)
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
    IF p_nota IS NULL THEN
        RETURN 'sin información completa';
    ELSIF p_nota >= 3.0 THEN
        RETURN 'aprobada';
    ELSE
        RETURN 'reprobada';
    END IF;
END;
$$;