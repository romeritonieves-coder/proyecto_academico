-- ============================================================================
-- 02_triggers.sql
-- Bloque 7: Triggers de auditoría, validación e integridad concurrente
-- PostgreSQL 16 - Esquema: academico
-- ============================================================================

SET search_path TO academico, public;

-- 7.1 Auditoría de actualizaciones de los datos principales de un estudiante
CREATE OR REPLACE FUNCTION academico.fn_trg_auditoria_estudiantes()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF (OLD.documento, OLD.nombres, OLD.apellidos, OLD.correo, OLD.telefono, OLD.estado, OLD.programa_id)
       IS DISTINCT FROM
       (NEW.documento, NEW.nombres, NEW.apellidos, NEW.correo, NEW.telefono, NEW.estado, NEW.programa_id) THEN

        INSERT INTO academico.auditoria (
            tabla, operacion, registro_id, valor_anterior, valor_nuevo, usuario, fecha
        ) VALUES (
            'estudiantes',
            TG_OP,
            NEW.id,
            jsonb_build_object(
                'documento',   OLD.documento,
                'nombres',     OLD.nombres,
                'apellidos',   OLD.apellidos,
                'correo',      OLD.correo,
                'telefono',    OLD.telefono,
                'estado',      OLD.estado,
                'programa_id', OLD.programa_id
            ),
            jsonb_build_object(
                'documento',   NEW.documento,
                'nombres',     NEW.nombres,
                'apellidos',   NEW.apellidos,
                'correo',      NEW.correo,
                'telefono',    NEW.telefono,
                'estado',      NEW.estado,
                'programa_id', NEW.programa_id
            ),
            CURRENT_USER,
            CURRENT_TIMESTAMP
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_01_auditoria_estudiantes
AFTER UPDATE ON academico.estudiantes
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_auditoria_estudiantes();

-- 7.2 Auditoría cuando cambia el estado de una matrícula
CREATE OR REPLACE FUNCTION academico.fn_trg_auditoria_estado_matricula()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.estado IS DISTINCT FROM NEW.estado THEN
        INSERT INTO academico.auditoria (
            tabla, operacion, registro_id, valor_anterior, valor_nuevo, usuario, fecha
        ) VALUES (
            'matriculas',
            TG_OP,
            NEW.id,
            jsonb_build_object('estado', OLD.estado, 'grupo_id', OLD.grupo_id, 'estudiante_id', OLD.estudiante_id),
            jsonb_build_object('estado', NEW.estado, 'grupo_id', NEW.grupo_id, 'estudiante_id', NEW.estudiante_id),
            CURRENT_USER,
            CURRENT_TIMESTAMP
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_02_auditoria_estado_matricula
AFTER UPDATE OF estado ON academico.matriculas
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_auditoria_estado_matricula();

-- 7.3 Impedir confirmar una matrícula de un estudiante inactivo
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_estudiante_activo()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado_estudiante VARCHAR(20);
BEGIN
    IF NEW.estado = 'confirmada' THEN
        SELECT estado
        INTO v_estado_estudiante
        FROM academico.estudiantes
        WHERE id = NEW.estudiante_id;

        IF v_estado_estudiante IS NULL THEN
            RAISE EXCEPTION 'El estudiante con id % no existe.', NEW.estudiante_id
                USING ERRCODE = 'foreign_key_violation';
        END IF;

        IF v_estado_estudiante <> 'activo' THEN
            RAISE EXCEPTION 'No se puede confirmar la matrícula: el estudiante % no está activo (estado actual: %).',
                NEW.estudiante_id, v_estado_estudiante;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_03_validar_estudiante_activo
BEFORE INSERT OR UPDATE ON academico.matriculas
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_estudiante_activo();

-- 7.4 Impedir confirmar matrícula en grupo no abierto o período no abierto
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_grupo_periodo_abierto()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado_grupo   VARCHAR(20);
    v_estado_periodo VARCHAR(20);
BEGIN
    IF NEW.estado = 'confirmada' THEN
        SELECT g.estado, p.estado
        INTO v_estado_grupo, v_estado_periodo
        FROM academico.grupos g
        JOIN academico.periodos p ON p.id = g.periodo_id
        WHERE g.id = NEW.grupo_id;

        IF v_estado_grupo IS NULL THEN
            RAISE EXCEPTION 'El grupo con id % no existe.', NEW.grupo_id
                USING ERRCODE = 'foreign_key_violation';
        END IF;

        IF v_estado_grupo <> 'abierto' THEN
            RAISE EXCEPTION 'No se puede confirmar la matrícula: el grupo % no está abierto (estado: %).',
                NEW.grupo_id, v_estado_grupo;
        END IF;

        IF v_estado_periodo <> 'abierto' THEN
            RAISE EXCEPTION 'No se puede confirmar la matrícula: el período del grupo % no está abierto (estado: %).',
                NEW.grupo_id, v_estado_periodo;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_04_validar_grupo_periodo_abierto
BEFORE INSERT OR UPDATE ON academico.matriculas
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_grupo_periodo_abierto();

-- 7.5 Validar que el curso del grupo pertenezca al programa actual del estudiante
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_curso_programa_estudiante()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_programa_id INTEGER;
    v_curso_id    INTEGER;
    v_pertenece   BOOLEAN;
BEGIN
    IF NEW.estado = 'confirmada' THEN
        SELECT programa_id INTO v_programa_id
        FROM academico.estudiantes
        WHERE id = NEW.estudiante_id;

        SELECT curso_id INTO v_curso_id
        FROM academico.grupos
        WHERE id = NEW.grupo_id;

        SELECT EXISTS (
            SELECT 1
            FROM academico.programa_cursos
            WHERE programa_id = v_programa_id
              AND curso_id = v_curso_id
        ) INTO v_pertenece;

        IF NOT v_pertenece THEN
            RAISE EXCEPTION 'El curso (id %) del grupo % no pertenece al programa actual (id %) del estudiante %.',
                v_curso_id, NEW.grupo_id, v_programa_id, NEW.estudiante_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_05_validar_curso_programa_estudiante
BEFORE INSERT OR UPDATE ON academico.matriculas
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_curso_programa_estudiante();

-- 7.6 Impedir superar el cupo por matrículas confirmadas (control concurrente)
-- Estrategia: bloquea la fila del grupo con FOR UPDATE para serializar
-- confirmaciones simultáneas y evitar sobreventa del último cupo.
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_cupo_matricula()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_cupo        INTEGER;
    v_confirmadas INTEGER;
BEGIN
    IF NEW.estado = 'confirmada' THEN
        SELECT cupo
        INTO v_cupo
        FROM academico.grupos
        WHERE id = NEW.grupo_id
        FOR UPDATE;

        IF v_cupo IS NULL THEN
            RAISE EXCEPTION 'El grupo con id % no existe.', NEW.grupo_id
                USING ERRCODE = 'foreign_key_violation';
        END IF;

        SELECT COUNT(*)
        INTO v_confirmadas
        FROM academico.matriculas
        WHERE grupo_id = NEW.grupo_id
          AND estado = 'confirmada'
          AND id IS DISTINCT FROM NEW.id;

        IF (v_confirmadas + 1) > v_cupo THEN
            RAISE EXCEPTION 'Cupo agotado para el grupo %: cupo máximo %, confirmadas actuales %.',
                NEW.grupo_id, v_cupo, v_confirmadas;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_06_validar_cupo_matricula
BEFORE INSERT OR UPDATE ON academico.matriculas
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_cupo_matricula();

-- 7.7 Impedir reducir el cupo por debajo de la ocupación confirmada
-- Coordinación con 7.6: el UPDATE sobre grupos toma bloqueo de fila sobre el
-- mismo registro que bloquea 7.6 con FOR UPDATE, serializando ambas operaciones.
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_reduccion_cupo()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_confirmadas INTEGER;
BEGIN
    IF NEW.cupo < 1 THEN
        RAISE EXCEPTION 'El cupo del grupo % debe ser un entero positivo.', NEW.id;
    END IF;

    IF NEW.cupo < OLD.cupo THEN
        SELECT COUNT(*)
        INTO v_confirmadas
        FROM academico.matriculas
        WHERE grupo_id = NEW.id
          AND estado = 'confirmada';

        IF NEW.cupo < v_confirmadas THEN
            RAISE EXCEPTION 'No se puede reducir el cupo del grupo % a %: existen % matrículas confirmadas.',
                NEW.id, NEW.cupo, v_confirmadas;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_07_validar_reduccion_cupo
BEFORE UPDATE OF cupo ON academico.grupos
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_reduccion_cupo();

-- 7.8 Impedir asignar como docente de un grupo a un docente inactivo
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_docente_activo()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado_docente VARCHAR(20);
BEGIN
    IF NEW.docente_id IS NOT NULL THEN
        SELECT estado
        INTO v_estado_docente
        FROM academico.docentes
        WHERE id = NEW.docente_id;

        IF v_estado_docente IS NULL THEN
            RAISE EXCEPTION 'El docente con id % no existe.', NEW.docente_id
                USING ERRCODE = 'foreign_key_violation';
        END IF;

        IF v_estado_docente <> 'activo' THEN
            RAISE EXCEPTION 'No se puede asignar el docente % al grupo: su estado es %.',
                NEW.docente_id, v_estado_docente;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_08_validar_docente_activo
BEFORE INSERT OR UPDATE OF docente_id ON academico.grupos
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_docente_activo();

-- 7.9 Impedir eliminar un estudiante con matrículas asociadas (complementa FK RESTRICT)
CREATE OR REPLACE FUNCTION academico.fn_trg_impedir_borrar_estudiante()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM academico.matriculas
        WHERE estudiante_id = OLD.id
    ) THEN
        RAISE EXCEPTION 'No se puede eliminar el estudiante %: tiene matrículas asociadas.', OLD.id;
    END IF;

    RETURN OLD;
END;
$$;

CREATE OR REPLACE TRIGGER trg_09_impedir_borrar_estudiante
BEFORE DELETE ON academico.estudiantes
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_impedir_borrar_estudiante();

-- 7.10 Impedir eliminar un curso con grupos asociados (complementa FK RESTRICT)
CREATE OR REPLACE FUNCTION academico.fn_trg_impedir_borrar_curso()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM academico.grupos
        WHERE curso_id = OLD.id
    ) THEN
        RAISE EXCEPTION 'No se puede eliminar el curso %: tiene grupos asociados.', OLD.id;
    END IF;

    RETURN OLD;
END;
$$;

CREATE OR REPLACE TRIGGER trg_10_impedir_borrar_curso
BEFORE DELETE ON academico.cursos
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_impedir_borrar_curso();

-- 7.11 Validar que la nota esté entre 0 y 5 (complementa CHECK)
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_rango_nota()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.nota IS NULL OR NEW.nota < 0 OR NEW.nota > 5 THEN
        RAISE EXCEPTION 'La nota (%) debe estar comprendida entre 0.00 y 5.00.', NEW.nota;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_11_validar_rango_nota
BEFORE INSERT OR UPDATE OF nota ON academico.calificaciones
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_rango_nota();

-- 7.12 Impedir calificar actividad de otro grupo, matrícula no confirmada o actividad inactiva
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_calificacion_grupo()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_mat_grupo_id  INTEGER;
    v_mat_estado    VARCHAR(20);
    v_act_grupo_id  INTEGER;
    v_act_estado    VARCHAR(20);
BEGIN
    SELECT grupo_id, estado
    INTO v_mat_grupo_id, v_mat_estado
    FROM academico.matriculas
    WHERE id = NEW.matricula_id;

    SELECT grupo_id, estado
    INTO v_act_grupo_id, v_act_estado
    FROM academico.actividades
    WHERE id = NEW.actividad_id;

    IF v_mat_grupo_id IS NULL THEN
        RAISE EXCEPTION 'La matrícula % no existe.', NEW.matricula_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF v_act_grupo_id IS NULL THEN
        RAISE EXCEPTION 'La actividad % no existe.', NEW.actividad_id
            USING ERRCODE = 'foreign_key_violation';
    END IF;

    IF v_mat_grupo_id <> v_act_grupo_id THEN
        RAISE EXCEPTION 'La actividad % (grupo %) no pertenece al mismo grupo (%) de la matrícula %.',
            NEW.actividad_id, v_act_grupo_id, v_mat_grupo_id, NEW.matricula_id;
    END IF;

    IF v_mat_estado <> 'confirmada' THEN
        RAISE EXCEPTION 'Solo se pueden calificar matrículas confirmadas (matrícula % está en estado %).',
            NEW.matricula_id, v_mat_estado;
    END IF;

    IF v_act_estado <> 'activa' THEN
        RAISE EXCEPTION 'Solo se pueden calificar actividades activas (actividad % está en estado %).',
            NEW.actividad_id, v_act_estado;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_12_validar_calificacion_grupo
BEFORE INSERT OR UPDATE ON academico.calificaciones
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_calificacion_grupo();

-- 7.13 Auditoría del valor anterior y nuevo de una calificación modificada
CREATE OR REPLACE FUNCTION academico.fn_trg_auditoria_calificaciones()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.nota IS DISTINCT FROM NEW.nota THEN
        INSERT INTO academico.auditoria (
            tabla, operacion, registro_id, valor_anterior, valor_nuevo, usuario, fecha
        ) VALUES (
            'calificaciones',
            TG_OP,
            NEW.id,
            jsonb_build_object(
                'matricula_id', OLD.matricula_id,
                'actividad_id', OLD.actividad_id,
                'nota',         OLD.nota
            ),
            jsonb_build_object(
                'matricula_id', NEW.matricula_id,
                'actividad_id', NEW.actividad_id,
                'nota',         NEW.nota
            ),
            CURRENT_USER,
            CURRENT_TIMESTAMP
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_13_auditoria_calificaciones
AFTER UPDATE OF nota ON academico.calificaciones
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_auditoria_calificaciones();

-- 7.14 Impedir que la suma de pesos de actividades activas supere el 100 %
-- Estrategia de concurrencia: bloquea el grupo padre con FOR UPDATE antes de sumar.
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_peso_actividades()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_suma_otros NUMERIC(7, 2);
BEGIN
    IF NEW.estado = 'activa' THEN
        PERFORM 1
        FROM academico.grupos
        WHERE id = NEW.grupo_id
        FOR UPDATE;

        SELECT COALESCE(SUM(peso), 0)
        INTO v_suma_otros
        FROM academico.actividades
        WHERE grupo_id = NEW.grupo_id
          AND estado = 'activa'
          AND id IS DISTINCT FROM NEW.id;

        IF (v_suma_otros + NEW.peso) > 100 THEN
            RAISE EXCEPTION 'La suma de pesos activos del grupo % superaría 100 (actual: %, nuevo peso: %, total: %).',
                NEW.grupo_id, v_suma_otros, NEW.peso, (v_suma_otros + NEW.peso);
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_14_validar_peso_actividades
BEFORE INSERT OR UPDATE ON academico.actividades
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_peso_actividades();

-- 7.15 Auditoría cuando se cierra o cancela un grupo
CREATE OR REPLACE FUNCTION academico.fn_trg_auditoria_cierre_cancelacion_grupo()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.estado IS DISTINCT FROM NEW.estado
       AND NEW.estado IN ('cerrado', 'cancelado') THEN

        INSERT INTO academico.auditoria (
            tabla, operacion, registro_id, valor_anterior, valor_nuevo, usuario, fecha
        ) VALUES (
            'grupos',
            TG_OP,
            NEW.id,
            jsonb_build_object('codigo', OLD.codigo, 'estado', OLD.estado),
            jsonb_build_object('codigo', NEW.codigo, 'estado', NEW.estado),
            CURRENT_USER,
            CURRENT_TIMESTAMP
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_15_auditoria_cierre_cancelacion_grupo
AFTER UPDATE OF estado ON academico.grupos
FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_auditoria_cierre_cancelacion_grupo();