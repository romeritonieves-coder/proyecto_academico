-- ============================================================================
-- 04_procedimientos.sql
-- Bloque 5: Procedimientos almacenados en PL/pgSQL
-- PostgreSQL 16 - Esquema: academico
-- ============================================================================

SET search_path TO academico, public;

-- ============================================================================
-- 5.1 Registrar un estudiante validando documento único y existencia del programa
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_registrar_estudiante(
    p_documento   VARCHAR(30),
    p_nombres     VARCHAR(80),
    p_apellidos   VARCHAR(80),
    p_programa_id INTEGER,
    p_correo      VARCHAR(120) DEFAULT NULL,
    p_telefono    VARCHAR(30)  DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_nuevo_id INTEGER;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.programas WHERE id = p_programa_id) THEN
        RAISE EXCEPTION 'El programa con id % no existe.', p_programa_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF EXISTS (SELECT 1 FROM academico.estudiantes WHERE documento = p_documento) THEN
        RAISE EXCEPTION 'Ya existe un estudiante registrado con el documento %.', p_documento
            USING ERRCODE = 'unique_violation';
    END IF;

    IF p_correo IS NOT NULL AND EXISTS (SELECT 1 FROM academico.estudiantes WHERE correo = p_correo) THEN
        RAISE EXCEPTION 'Ya existe un estudiante registrado con el correo %.', p_correo
            USING ERRCODE = 'unique_violation';
    END IF;

    INSERT INTO academico.estudiantes (documento, nombres, apellidos, correo, telefono, programa_id)
    VALUES (p_documento, p_nombres, p_apellidos, p_correo, p_telefono, p_programa_id)
    RETURNING id INTO v_nuevo_id;

    RAISE NOTICE 'Estudiante registrado exitosamente con id %.', v_nuevo_id;
END;
$$;

-- ============================================================================
-- 5.2 Registrar un docente con documento único
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_registrar_docente(
    p_documento         VARCHAR(30),
    p_nombres           VARCHAR(80),
    p_apellidos         VARCHAR(80),
    p_correo            VARCHAR(120),
    p_fecha_vinculacion DATE DEFAULT CURRENT_DATE
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_nuevo_id INTEGER;
BEGIN
    IF EXISTS (SELECT 1 FROM academico.docentes WHERE documento = p_documento) THEN
        RAISE EXCEPTION 'Ya existe un docente registrado con el documento %.', p_documento
            USING ERRCODE = 'unique_violation';
    END IF;

    IF EXISTS (SELECT 1 FROM academico.docentes WHERE correo = p_correo) THEN
        RAISE EXCEPTION 'Ya existe un docente registrado con el correo %.', p_correo
            USING ERRCODE = 'unique_violation';
    END IF;

    INSERT INTO academico.docentes (documento, nombres, apellidos, correo, fecha_vinculacion)
    VALUES (p_documento, p_nombres, p_apellidos, p_correo, p_fecha_vinculacion)
    RETURNING id INTO v_nuevo_id;

    RAISE NOTICE 'Docente registrado exitosamente con id %.', v_nuevo_id;
END;
$$;

-- ============================================================================
-- 5.3 Crear un grupo verificando curso, período, sede, cupo y docente opcional
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_crear_grupo(
    p_codigo     VARCHAR(20),
    p_curso_id   INTEGER,
    p_periodo_id INTEGER,
    p_sede_id    INTEGER,
    p_cupo       INTEGER,
    p_docente_id INTEGER DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_nuevo_id INTEGER;
BEGIN
    IF p_cupo IS NULL OR p_cupo <= 0 THEN
        RAISE EXCEPTION 'El cupo del grupo debe ser un entero positivo (recibido: %).', p_cupo;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM academico.cursos WHERE id = p_curso_id) THEN
        RAISE EXCEPTION 'El curso con id % no existe.', p_curso_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM academico.periodos WHERE id = p_periodo_id) THEN
        RAISE EXCEPTION 'El período con id % no existe.', p_periodo_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM academico.sedes WHERE id = p_sede_id) THEN
        RAISE EXCEPTION 'La sede con id % no existe.', p_sede_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF p_docente_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM academico.docentes WHERE id = p_docente_id AND estado = 'activo'
    ) THEN
        RAISE EXCEPTION 'El docente % no existe o no está activo.', p_docente_id;
    END IF;

    INSERT INTO academico.grupos (codigo, curso_id, periodo_id, sede_id, docente_id, cupo, estado)
    VALUES (p_codigo, p_curso_id, p_periodo_id, p_sede_id, p_docente_id, p_cupo, 'abierto')
    RETURNING id INTO v_nuevo_id;

    RAISE NOTICE 'Grupo % creado exitosamente con id %.', p_codigo, v_nuevo_id;
END;
$$;

-- ============================================================================
-- 5.4 Confirmar una matrícula o reactivar su registro cancelado/pendiente
-- Control de concurrencia:
--   Bloquea la fila del grupo en academico.grupos con FOR UPDATE antes de
--   validar el cupo disponible. Así, dos sesiones compitiendo por el último
--   cupo se serializan: la primera confirma y la segunda ve ocupación llena.
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_confirmar_matricula(
    p_estudiante_id INTEGER,
    p_grupo_id      INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_est_estado     VARCHAR(20);
    v_programa_id    INTEGER;
    v_curso_id       INTEGER;
    v_grupo_estado   VARCHAR(20);
    v_periodo_estado VARCHAR(20);
    v_cupo           INTEGER;
    v_confirmadas    INTEGER;
    v_mat_id         INTEGER;
    v_mat_estado     VARCHAR(20);
BEGIN
    -- 1. Bloquear el grupo para serializar la competencia por el último cupo
    SELECT g.curso_id, g.estado, p.estado, g.cupo
    INTO v_curso_id, v_grupo_estado, v_periodo_estado, v_cupo
    FROM academico.grupos g
    JOIN academico.periodos p ON p.id = g.periodo_id
    WHERE g.id = p_grupo_id
    FOR UPDATE OF g;

    IF v_curso_id IS NULL THEN
        RAISE EXCEPTION 'El grupo con id % no existe.', p_grupo_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    -- 2. Validar estudiante activo y programa
    SELECT estado, programa_id
    INTO v_est_estado, v_programa_id
    FROM academico.estudiantes
    WHERE id = p_estudiante_id;

    IF v_est_estado IS NULL THEN
        RAISE EXCEPTION 'El estudiante con id % no existe.', p_estudiante_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF v_est_estado <> 'activo' THEN
        RAISE EXCEPTION 'El estudiante % no está activo (estado: %).', p_estudiante_id, v_est_estado;
    END IF;

    -- 3. Validar grupo abierto y período abierto
    IF v_grupo_estado <> 'abierto' THEN
        RAISE EXCEPTION 'El grupo % no está abierto (estado: %).', p_grupo_id, v_grupo_estado;
    END IF;

    IF v_periodo_estado <> 'abierto' THEN
        RAISE EXCEPTION 'El período del grupo % no está abierto (estado: %).', p_grupo_id, v_periodo_estado;
    END IF;

    -- 4. Validar que el curso pertenezca al programa actual del estudiante
    IF NOT EXISTS (
        SELECT 1
        FROM academico.programa_cursos
        WHERE programa_id = v_programa_id
          AND curso_id = v_curso_id
    ) THEN
        RAISE EXCEPTION 'El curso (id %) del grupo % no pertenece al programa (id %) del estudiante %.',
            v_curso_id, p_grupo_id, v_programa_id, p_estudiante_id;
    END IF;

    -- 5. Revisar si ya existe matrícula previa (pendiente, confirmada o cancelada)
    SELECT id, estado
    INTO v_mat_id, v_mat_estado
    FROM academico.matriculas
    WHERE estudiante_id = p_estudiante_id
      AND grupo_id = p_grupo_id;

    IF v_mat_estado = 'confirmada' THEN
        RAISE EXCEPTION 'El estudiante % ya tiene una matrícula confirmada en el grupo %.',
            p_estudiante_id, p_grupo_id;
    END IF;

    -- 6. Verificar disponibilidad de cupo bajo el bloqueo FOR UPDATE
    SELECT COUNT(*)::INTEGER
    INTO v_confirmadas
    FROM academico.matriculas
    WHERE grupo_id = p_grupo_id
      AND estado = 'confirmada';

    IF v_confirmadas >= v_cupo THEN
        RAISE EXCEPTION 'No hay cupos disponibles en el grupo % (cupo: %, confirmadas: %).',
            p_grupo_id, v_cupo, v_confirmadas;
    END IF;

    -- 7. Insertar nueva matrícula o reactivar/confirmar la existente
    IF v_mat_id IS NULL THEN
        INSERT INTO academico.matriculas (estudiante_id, grupo_id, fecha_matricula, estado)
        VALUES (p_estudiante_id, p_grupo_id, CURRENT_TIMESTAMP, 'confirmada')
        RETURNING id INTO v_mat_id;

        RAISE NOTICE 'Matrícula % creada y confirmada (estudiante %, grupo %).',
            v_mat_id, p_estudiante_id, p_grupo_id;
    ELSE
        UPDATE academico.matriculas
        SET estado = 'confirmada',
            fecha_matricula = CURRENT_TIMESTAMP
        WHERE id = v_mat_id;

        RAISE NOTICE 'Matrícula % reactivada/confirmada desde estado % (estudiante %, grupo %).',
            v_mat_id, v_mat_estado, p_estudiante_id, p_grupo_id;
    END IF;
END;
$$;

-- ============================================================================
-- 5.5 Cancelar una matrícula conservando historial y liberando cupo
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_cancelar_matricula(
    p_matricula_id INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado VARCHAR(20);
BEGIN
    SELECT estado
    INTO v_estado
    FROM academico.matriculas
    WHERE id = p_matricula_id
    FOR UPDATE;

    IF v_estado IS NULL THEN
        RAISE EXCEPTION 'La matrícula con id % no existe.', p_matricula_id;
    END IF;

    IF v_estado = 'cancelada' THEN
        RAISE NOTICE 'La matrícula % ya se encontraba cancelada.', p_matricula_id;
        RETURN;
    END IF;

    UPDATE academico.matriculas
    SET estado = 'cancelada'
    WHERE id = p_matricula_id;

    RAISE NOTICE 'Matrícula % cancelada (estado anterior: %). Historial conservado.', p_matricula_id, v_estado;
END;
$$;

-- ============================================================================
-- 5.6 Asignar un docente activo a un grupo abierto
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_asignar_docente_grupo(
    p_grupo_id   INTEGER,
    p_docente_id INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_grupo_estado   VARCHAR(20);
    v_docente_estado VARCHAR(20);
BEGIN
    SELECT estado INTO v_grupo_estado
    FROM academico.grupos
    WHERE id = p_grupo_id;

    IF v_grupo_estado IS NULL THEN
        RAISE EXCEPTION 'El grupo % no existe.', p_grupo_id;
    END IF;

    IF v_grupo_estado <> 'abierto' THEN
        RAISE EXCEPTION 'Solo se puede asignar docente a un grupo abierto (grupo % está en estado %).',
            p_grupo_id, v_grupo_estado;
    END IF;

    SELECT estado INTO v_docente_estado
    FROM academico.docentes
    WHERE id = p_docente_id;

    IF v_docente_estado IS NULL THEN
        RAISE EXCEPTION 'El docente % no existe.', p_docente_id;
    END IF;

    IF v_docente_estado <> 'activo' THEN
        RAISE EXCEPTION 'El docente % no está activo (estado: %).', p_docente_id, v_docente_estado;
    END IF;

    UPDATE academico.grupos
    SET docente_id = p_docente_id
    WHERE id = p_grupo_id;

    RAISE NOTICE 'Docente % asignado correctamente al grupo %.', p_docente_id, p_grupo_id;
END;
$$;

-- ============================================================================
-- 5.7 Modificar el cupo de un grupo sin dejarlo por debajo de las confirmadas
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_modificar_cupo_grupo(
    p_grupo_id   INTEGER,
    p_nuevo_cupo INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_cupo_actual INTEGER;
    v_confirmadas INTEGER;
BEGIN
    IF p_nuevo_cupo IS NULL OR p_nuevo_cupo <= 0 THEN
        RAISE EXCEPTION 'El nuevo cupo debe ser un entero positivo (recibido: %).', p_nuevo_cupo;
    END IF;

    SELECT cupo
    INTO v_cupo_actual
    FROM academico.grupos
    WHERE id = p_grupo_id
    FOR UPDATE;

    IF v_cupo_actual IS NULL THEN
        RAISE EXCEPTION 'El grupo % no existe.', p_grupo_id;
    END IF;

    SELECT COUNT(*)::INTEGER
    INTO v_confirmadas
    FROM academico.matriculas
    WHERE grupo_id = p_grupo_id
      AND estado = 'confirmada';

    IF p_nuevo_cupo < v_confirmadas THEN
        RAISE EXCEPTION 'No se puede cambiar el cupo del grupo % a %: tiene % matrículas confirmadas.',
            p_grupo_id, p_nuevo_cupo, v_confirmadas;
    END IF;

    UPDATE academico.grupos
    SET cupo = p_nuevo_cupo
    WHERE id = p_grupo_id;

    RAISE NOTICE 'Cupo del grupo % actualizado de % a % (ocupación actual: %).',
        p_grupo_id, v_cupo_actual, p_nuevo_cupo, v_confirmadas;
END;
$$;

-- ============================================================================
-- 5.8 Asociar un curso a un programa evitando duplicados
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_asociar_curso_programa(
    p_programa_id INTEGER,
    p_curso_id    INTEGER
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.programas WHERE id = p_programa_id) THEN
        RAISE EXCEPTION 'El programa % no existe.', p_programa_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM academico.cursos WHERE id = p_curso_id) THEN
        RAISE EXCEPTION 'El curso % no existe.', p_curso_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM academico.programa_cursos
        WHERE programa_id = p_programa_id
          AND curso_id = p_curso_id
    ) THEN
        RAISE EXCEPTION 'El curso % ya está asociado al programa %.', p_curso_id, p_programa_id
            USING ERRCODE = 'unique_violation';
    END IF;

    INSERT INTO academico.programa_cursos (programa_id, curso_id)
    VALUES (p_programa_id, p_curso_id);

    RAISE NOTICE 'Curso % asociado correctamente al programa %.', p_curso_id, p_programa_id;
END;
$$;

-- ============================================================================
-- 5.9 Registrar una actividad activa verificando que la suma no supere 100 %
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_registrar_actividad(
    p_grupo_id INTEGER,
    p_nombre   VARCHAR(100),
    p_fecha    DATE,
    p_peso     NUMERIC(5, 2)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_suma_actual NUMERIC(7, 2);
    v_nuevo_id    INTEGER;
BEGIN
    IF p_peso IS NULL OR p_peso <= 0 OR p_peso > 100 THEN
        RAISE EXCEPTION 'El peso debe estar entre 0.01 y 100.00 (recibido: %).', p_peso;
    END IF;

    -- Bloquear fila del grupo para serializar altas concurrentes de actividades
    PERFORM 1
    FROM academico.grupos
    WHERE id = p_grupo_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El grupo % no existe.', p_grupo_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    SELECT COALESCE(SUM(peso), 0)
    INTO v_suma_actual
    FROM academico.actividades
    WHERE grupo_id = p_grupo_id
      AND estado = 'activa';

    IF (v_suma_actual + p_peso) > 100 THEN
        RAISE EXCEPTION 'La actividad excede el 100%% en el grupo % (actual: % %%, nuevo: % %%, total: % %%).',
            p_grupo_id, v_suma_actual, p_peso, (v_suma_actual + p_peso);
    END IF;

    INSERT INTO academico.actividades (grupo_id, nombre, fecha, peso, estado)
    VALUES (p_grupo_id, p_nombre, p_fecha, p_peso, 'activa')
    RETURNING id INTO v_nuevo_id;

    RAISE NOTICE 'Actividad % (%) registrada en grupo %. Peso acumulado: % %%.',
        v_nuevo_id, p_nombre, p_grupo_id, (v_suma_actual + p_peso);
END;
$$;

-- ============================================================================
-- 5.10 Registrar o actualizar una calificación validando relaciones, estados y rango
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_registrar_calificacion(
    p_matricula_id INTEGER,
    p_actividad_id INTEGER,
    p_nota         NUMERIC(4, 2)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_mat_grupo  INTEGER;
    v_mat_estado VARCHAR(20);
    v_act_grupo  INTEGER;
    v_act_estado VARCHAR(20);
BEGIN
    IF p_nota IS NULL OR p_nota < 0 OR p_nota > 5 THEN
        RAISE EXCEPTION 'La nota debe estar entre 0.00 y 5.00 (recibida: %).', p_nota;
    END IF;

    SELECT grupo_id, estado
    INTO v_mat_grupo, v_mat_estado
    FROM academico.matriculas
    WHERE id = p_matricula_id;

    IF v_mat_grupo IS NULL THEN
        RAISE EXCEPTION 'La matrícula % no existe.', p_matricula_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF v_mat_estado <> 'confirmada' THEN
        RAISE EXCEPTION 'La matrícula % no está confirmada (estado: %).', p_matricula_id, v_mat_estado;
    END IF;

    SELECT grupo_id, estado
    INTO v_act_grupo, v_act_estado
    FROM academico.actividades
    WHERE id = p_actividad_id;

    IF v_act_grupo IS NULL THEN
        RAISE EXCEPTION 'La actividad % no existe.', p_actividad_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF v_act_estado <> 'activa' THEN
        RAISE EXCEPTION 'La actividad % no está activa (estado: %).', p_actividad_id, v_act_estado;
    END IF;

    IF v_mat_grupo <> v_act_grupo THEN
        RAISE EXCEPTION 'La actividad % (grupo %) no corresponde al grupo % de la matrícula %.',
            p_actividad_id, v_act_grupo, v_mat_grupo, p_matricula_id;
    END IF;

    INSERT INTO academico.calificaciones (matricula_id, actividad_id, nota, fecha_registro)
    VALUES (p_matricula_id, p_actividad_id, p_nota, CURRENT_TIMESTAMP)
    ON CONFLICT (matricula_id, actividad_id)
    DO UPDATE SET
        nota = EXCLUDED.nota,
        fecha_registro = CURRENT_TIMESTAMP;

    RAISE NOTICE 'Calificación registrada/actualizada: matrícula %, actividad %, nota %.',
        p_matricula_id, p_actividad_id, p_nota;
END;
$$;

-- ============================================================================
-- 5.11 Mostrar mediante RAISE NOTICE matrículas confirmadas y cupos disponibles
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_mostrar_ocupacion_grupo(
    p_grupo_id INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_codigo      VARCHAR(20);
    v_cupo        INTEGER;
    v_confirmadas INTEGER;
    v_disponibles INTEGER;
BEGIN
    SELECT codigo, cupo
    INTO v_codigo, v_cupo
    FROM academico.grupos
    WHERE id = p_grupo_id;

    IF v_codigo IS NULL THEN
        RAISE EXCEPTION 'El grupo % no existe.', p_grupo_id;
    END IF;

    SELECT COUNT(*)::INTEGER
    INTO v_confirmadas
    FROM academico.matriculas
    WHERE grupo_id = p_grupo_id
      AND estado = 'confirmada';

    v_disponibles := academico.fn_cupos_disponibles_grupo(p_grupo_id);

    RAISE NOTICE 'Grupo % (id %): cupo total = %, matrículas confirmadas = %, cupos disponibles = %.',
        v_codigo, p_grupo_id, v_cupo, v_confirmadas, v_disponibles;
END;
$$;

-- ============================================================================
-- 5.12 Calcular y mostrar la nota final de una matrícula o informar si está incompleta
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_mostrar_nota_final_matricula(
    p_matricula_id INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado VARCHAR(20);
    v_nota   NUMERIC(4, 2);
    v_clasif VARCHAR(30);
BEGIN
    SELECT estado
    INTO v_estado
    FROM academico.matriculas
    WHERE id = p_matricula_id;

    IF v_estado IS NULL THEN
        RAISE EXCEPTION 'La matrícula % no existe.', p_matricula_id;
    END IF;

    v_nota   := academico.fn_nota_final_matricula(p_matricula_id);
    v_clasif := academico.fn_clasificar_nota_final(v_nota);

    IF v_nota IS NULL THEN
        RAISE NOTICE 'Matrícula % (estado: %): sin información completa (pesos incompletos o calificaciones faltantes).',
            p_matricula_id, v_estado;
    ELSE
        RAISE NOTICE 'Matrícula %: nota final = % (%).', p_matricula_id, v_nota, v_clasif;
    END IF;
END;
$$;

-- ============================================================================
-- 5.13 Cerrar un grupo solo si actividades activas suman 100 % y todas las
--      matrículas confirmadas tienen nota final completa
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_cerrar_grupo(
    p_grupo_id INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado       VARCHAR(20);
    v_suma_pesos   NUMERIC(7, 2);
    v_incompletas  INTEGER;
BEGIN
    SELECT estado
    INTO v_estado
    FROM academico.grupos
    WHERE id = p_grupo_id
    FOR UPDATE;

    IF v_estado IS NULL THEN
        RAISE EXCEPTION 'El grupo % no existe.', p_grupo_id;
    END IF;

    IF v_estado <> 'abierto' THEN
        RAISE EXCEPTION 'Solo se puede cerrar un grupo abierto (grupo % está en estado %).',
            p_grupo_id, v_estado;
    END IF;

    SELECT COALESCE(SUM(peso), 0)
    INTO v_suma_pesos
    FROM academico.actividades
    WHERE grupo_id = p_grupo_id
      AND estado = 'activa';

    IF v_suma_pesos <> 100 THEN
        RAISE EXCEPTION 'No se puede cerrar el grupo %: las actividades activas suman % %% (se requiere exactamente 100%%).',
            p_grupo_id, v_suma_pesos;
    END IF;

    SELECT COUNT(*)::INTEGER
    INTO v_incompletas
    FROM academico.matriculas m
    WHERE m.grupo_id = p_grupo_id
      AND m.estado = 'confirmada'
      AND academico.fn_nota_final_matricula(m.id) IS NULL;

    IF v_incompletas > 0 THEN
        RAISE EXCEPTION 'No se puede cerrar el grupo %: existen % matrículas confirmadas sin nota final completa.',
            p_grupo_id, v_incompletas;
    END IF;

    -- El trigger trg_15_auditoria_cierre_cancelacion_grupo registra la auditoría automáticamente
    UPDATE academico.grupos
    SET estado = 'cerrado'
    WHERE id = p_grupo_id;

    RAISE NOTICE 'Grupo % cerrado exitosamente.', p_grupo_id;
END;
$$;

-- ============================================================================
-- 5.14 Actualizar en una sola operación datos de contacto de un estudiante y
--      registrar el cambio en auditoría (delegado al trigger trg_01 para no duplicar)
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_actualizar_contacto_estudiante(
    p_estudiante_id  INTEGER,
    p_nuevo_correo   VARCHAR(120),
    p_nuevo_telefono VARCHAR(30)
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.estudiantes WHERE id = p_estudiante_id) THEN
        RAISE EXCEPTION 'El estudiante % no existe.', p_estudiante_id;
    END IF;

    -- Operación atómica única; trg_01_auditoria_estudiantes registra valor_anterior y valor_nuevo
    UPDATE academico.estudiantes
    SET correo   = p_nuevo_correo,
        telefono = p_nuevo_telefono
    WHERE id = p_estudiante_id;

    RAISE NOTICE 'Datos de contacto del estudiante % actualizados y auditados.', p_estudiante_id;
END;
$$;

-- ============================================================================
-- 5.15 Manejo de excepciones por duplicidad y clave foránea en matrícula
--      sin ocultar errores inesperados
-- ============================================================================
CREATE OR REPLACE PROCEDURE academico.sp_registrar_matricula_con_excepciones(
    p_estudiante_id INTEGER,
    p_grupo_id      INTEGER,
    p_estado        VARCHAR(20) DEFAULT 'pendiente'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_mat_id INTEGER;
BEGIN
    INSERT INTO academico.matriculas (estudiante_id, grupo_id, estado)
    VALUES (p_estudiante_id, p_grupo_id, p_estado)
    RETURNING id INTO v_mat_id;

    RAISE NOTICE 'Matrícula % registrada en estado %.', v_mat_id, p_estado;

EXCEPTION
    WHEN unique_violation THEN
        RAISE EXCEPTION 'Duplicidad detectada (SQLSTATE 23505): el estudiante % ya tiene una matrícula en el grupo %.',
            p_estudiante_id, p_grupo_id
            USING ERRCODE = 'unique_violation';
    WHEN foreign_key_violation THEN
        RAISE EXCEPTION 'Referencia inválida (SQLSTATE 23503): verifique que el estudiante % y el grupo % existan.',
            p_estudiante_id, p_grupo_id
            USING ERRCODE = 'foreign_key_violation';
    WHEN OTHERS THEN
        -- No se oculta ningún error inesperado (p. ej. reglas de cupo, estado o check): se relanza intacto
        RAISE NOTICE 'Error inesperado al registrar matrícula (SQLSTATE %): %', SQLSTATE, SQLERRM;
        RAISE;
END;
$$;