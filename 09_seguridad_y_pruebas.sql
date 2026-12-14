-- ============================================================================
-- 09_seguridad_y_pruebas.sql
-- Pruebas integrales de Bloques 5, 6 y 7 + Seguridad y Roles (GRANT/REVOKE)
-- PostgreSQL 16 - Esquema: academico
-- ============================================================================

SET TIME ZONE 'America/Bogota';
SET search_path TO academico, public;

-- ============================================================================
-- PARTE A: PRUEBAS DE FUNCIONES (BLOQUE 6)
-- ============================================================================
\echo '=== PRUEBAS BLOQUE 6: FUNCIONES ALMACENADAS ==='

\echo '--- 6.1 fn_estudiantes_activos_programa (Prog 1=4, Prog 4=0) ---'
SELECT
    academico.fn_estudiantes_activos_programa(1) AS activos_prog_1,
    academico.fn_estudiantes_activos_programa(4) AS activos_prog_4;

\echo '--- 6.2 fn_cupos_disponibles_grupo (G6=0, G9=1, G999=NULL) ---'
SELECT
    academico.fn_cupos_disponibles_grupo(6)   AS disp_grupo_6,
    academico.fn_cupos_disponibles_grupo(9)   AS disp_grupo_9,
    academico.fn_cupos_disponibles_grupo(999) AS disp_inexistente;

\echo '--- 6.3 fn_tiene_matricula_confirmada (Est 1 G6=t, Est 9 G7=f) ---'
SELECT
    academico.fn_tiene_matricula_confirmada(1, 6) AS est1_en_g6,
    academico.fn_tiene_matricula_confirmada(9, 7) AS est9_en_g7_pendiente;

\echo '--- 6.4 fn_nombre_completo_docente (Doc 1, NULL) ---'
SELECT
    academico.fn_nombre_completo_docente(1)    AS docente_1,
    academico.fn_nombre_completo_docente(NULL) AS sin_docente;

\echo '--- 6.5 y 6.8 fn_nota_final_matricula + fn_clasificar_nota_final ---'
SELECT
    m.id AS matricula_id,
    academico.fn_nota_final_matricula(m.id) AS nota_final,
    academico.fn_clasificar_nota_final(academico.fn_nota_final_matricula(m.id)) AS clasificacion
FROM academico.matriculas m
WHERE m.id IN (13, 15, 16, 17)
ORDER BY m.id;

\echo '--- 6.6 fn_grupos_periodo_ocupacion (Período 3: 2026-2) ---'
SELECT * FROM academico.fn_grupos_periodo_ocupacion(3);

\echo '--- 6.7 fn_estudiantes_notas_grupo (Grupo 6: 2026-2 BD-G1) ---'
SELECT * FROM academico.fn_estudiantes_notas_grupo(6);

-- ============================================================================
-- PARTE B: PRUEBAS DE PROCEDIMIENTOS (BLOQUE 5) Y TRIGGERS (BLOQUE 7)
-- Se ejecutan dentro de BEGIN ... ROLLBACK para verificar todos los casos
-- positivos, negativos y de auditoría sin alterar los datos semilla base.
-- ============================================================================
\echo '=== PRUEBAS BLOQUES 5 Y 7: PROCEDIMIENTOS, TRIGGERS Y AUDITORÍA ==='

BEGIN;

DO $$
DECLARE
    v_auditorias INTEGER;
BEGIN
    RAISE NOTICE '--- [5.1] sp_registrar_estudiante (válido, duplicado y FK inválida) ---';
    CALL academico.sp_registrar_estudiante('2001', 'Lucía', 'Luna', 1, 'lucia.luna@est.edu.co', '3009990001');
    BEGIN
        CALL academico.sp_registrar_estudiante('1001', 'Duplicado', 'Prueba', 1);
    EXCEPTION WHEN unique_violation THEN
        RAISE NOTICE 'OK [5.1 duplicado rechazado]: %', SQLERRM;
    END;
    BEGIN
        CALL academico.sp_registrar_estudiante('2002', 'SinProg', 'Prueba', 999);
    EXCEPTION WHEN foreign_key_violation THEN
        RAISE NOTICE 'OK [5.1 FK rechazada]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [5.2] sp_registrar_docente (válido y duplicado) ---';
    CALL academico.sp_registrar_docente('DOC099', 'Mateo', 'Morales', 'mateo.morales@institucion.edu.co');
    BEGIN
        CALL academico.sp_registrar_docente('DOC001', 'Dup', 'Doc', 'otro@institucion.edu.co');
    EXCEPTION WHEN unique_violation THEN
        RAISE NOTICE 'OK [5.2 duplicado rechazado]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [5.3] sp_crear_grupo (válido y cupo inválido) ---';
    CALL academico.sp_crear_grupo('UX-G1', 7, 3, 2, 10, 4);
    BEGIN
        CALL academico.sp_crear_grupo('UX-G2', 7, 3, 2, 0, 4);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [5.3 cupo<=0 rechazado]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [5.4 / 7.3 / 7.4 / 7.5 / 7.6] sp_confirmar_matricula + triggers ---';
    -- Caso válido: confirmar matrícula nueva (Est 4 en Grupo 9, que tiene 1 cupo libre)
    CALL academico.sp_confirmar_matricula(4, 9);
    -- Caso válido: reactivar matrícula cancelada (Mat 27: Est 11 en Grupo 10) + dispara auditoría 7.2
    CALL academico.sp_confirmar_matricula(11, 10);
    -- [7.3] Estudiante inactivo (Est 5 en Grupo 8)
    BEGIN
        CALL academico.sp_confirmar_matricula(5, 8);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.3 estudiante inactivo rechazado]: %', SQLERRM;
    END;
    -- [7.4] Período no abierto (Est 4 en Grupo 13 de período 2027-1 planificado)
    BEGIN
        CALL academico.sp_confirmar_matricula(4, 13);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.4 período no abierto rechazado]: %', SQLERRM;
    END;
    -- [7.5] Curso fuera del programa del estudiante (Est 4 Prog 1 en Grupo 10 curso EST-201)
    BEGIN
        CALL academico.sp_confirmar_matricula(4, 10);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.5 curso ajeno al programa rechazado]: %', SQLERRM;
    END;
    -- [7.6] Grupo sin cupo (Est 4 en Grupo 6 que tiene 4/4)
    BEGIN
        CALL academico.sp_confirmar_matricula(4, 6);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.6 cupo agotado rechazado]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [5.5 / 7.2] sp_cancelar_matricula (conserva historial y audita) ---';
    CALL academico.sp_cancelar_matricula(26);

    RAISE NOTICE '--- [5.6 / 7.8] sp_asignar_docente_grupo (activo OK, inactivo rechazado) ---';
    CALL academico.sp_asignar_docente_grupo(10, 4);
    BEGIN
        CALL academico.sp_asignar_docente_grupo(10, 5);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.8 docente inactivo rechazado]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [5.7 / 7.7] sp_modificar_cupo_grupo (válido y por debajo de confirmadas) ---';
    CALL academico.sp_modificar_cupo_grupo(6, 5);
    BEGIN
        CALL academico.sp_modificar_cupo_grupo(6, 3);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.7 reducción bajo ocupación rechazada]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [5.8] sp_asociar_curso_programa (válido y duplicado) ---';
    CALL academico.sp_asociar_curso_programa(4, 8);
    BEGIN
        CALL academico.sp_asociar_curso_programa(1, 1);
    EXCEPTION WHEN unique_violation THEN
        RAISE NOTICE 'OK [5.8 asociación duplicada rechazada]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [5.9 / 7.14] sp_registrar_actividad (completa 100%% y rechaza >100%%) ---';
    CALL academico.sp_registrar_actividad(7, 'Taller Final', DATE '2026-11-25', 30.00);
    BEGIN
        CALL academico.sp_registrar_actividad(7, 'Extra Inválido', DATE '2026-11-28', 5.00);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.14 peso > 100%% rechazado]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [5.10 / 7.11 / 7.12 / 7.13] sp_registrar_calificacion + triggers ---';
    -- Inserta calificación faltante (mat 16, act 13) y luego la actualiza para disparar auditoría 7.13
    CALL academico.sp_registrar_calificacion(16, 13, 4.00);
    CALL academico.sp_registrar_calificacion(16, 13, 4.40);
    -- [7.11] Nota fuera de rango
    BEGIN
        CALL academico.sp_registrar_calificacion(16, 13, 5.50);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.11 nota fuera de rango rechazada]: %', SQLERRM;
    END;
    -- [7.12] Actividad de otro grupo (Mat 13 es de Grupo 6, Actividad 16 es de Grupo 8)
    BEGIN
        CALL academico.sp_registrar_calificacion(13, 16, 4.00);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.12 actividad de otro grupo rechazada]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [5.11 y 5.12] Procedimientos informativos con RAISE NOTICE ---';
    CALL academico.sp_mostrar_ocupacion_grupo(6);
    CALL academico.sp_mostrar_nota_final_matricula(13);
    CALL academico.sp_mostrar_nota_final_matricula(18);

    RAISE NOTICE '--- [5.13 / 7.15] sp_cerrar_grupo (completo OK, incompleto rechazado) ---';
    CALL academico.sp_cerrar_grupo(8);
    BEGIN
        CALL academico.sp_cerrar_grupo(9);
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [5.13 cierre grupo sin pesos 100%% rechazado]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [5.14 / 7.1] sp_actualizar_contacto_estudiante + auditoría ---';
    CALL academico.sp_actualizar_contacto_estudiante(4, 'diego.nuevo@est.edu.co', '3109998888');

    RAISE NOTICE '--- [5.15] sp_registrar_matricula_con_excepciones ---';
    BEGIN
        CALL academico.sp_registrar_matricula_con_excepciones(1, 6, 'pendiente');
    EXCEPTION WHEN unique_violation THEN
        RAISE NOTICE 'OK [5.15 unique_violation capturado]: %', SQLERRM;
    END;
    BEGIN
        CALL academico.sp_registrar_matricula_con_excepciones(9999, 6, 'pendiente');
    EXCEPTION WHEN foreign_key_violation THEN
        RAISE NOTICE 'OK [5.15 foreign_key_violation capturado]: %', SQLERRM;
    END;
    BEGIN
        CALL academico.sp_registrar_matricula_con_excepciones(4, 8, 'estado_invalido');
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'OK [5.15 error inesperado NO ocultado]: %', SQLERRM;
    END;

    RAISE NOTICE '--- [7.9 y 7.10] Protección contra borrado de estudiante/curso con dependencias ---';
    BEGIN
        DELETE FROM academico.estudiantes WHERE id = 1;
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.9 borrado de estudiante con matrículas impedido]: %', SQLERRM;
    END;
    BEGIN
        DELETE FROM academico.cursos WHERE id = 1;
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'OK [7.10 borrado de curso con grupos impedido]: %', SQLERRM;
    END;

    SELECT COUNT(*) INTO v_auditorias FROM academico.auditoria;
    RAISE NOTICE 'Total registros en academico.auditoria durante la prueba: % (6 iniciales + nuevos eventos).', v_auditorias;
END;
$$;

\echo '--- Muestra de registros generados en academico.auditoria durante las pruebas ---'
SELECT id, tabla, operacion, registro_id, valor_anterior, valor_nuevo, usuario
FROM academico.auditoria
ORDER BY id DESC
LIMIT 6;

ROLLBACK;

-- ============================================================================
-- PARTE C: SEGURIDAD, ROLES Y AUDITORÍA DE PERMISOS (Guía PostgreSQL.md)
-- ============================================================================
\echo '=== PARTE C: SEGURIDAD, ROLES, GRANT/REVOKE Y AUDITORÍA DE PRIVILEGIOS ==='

DO $$
BEGIN
    -- Roles de grupo (NOLOGIN)
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_consulta_academico') THEN
        CREATE ROLE rol_consulta_academico NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_operador_academico') THEN
        CREATE ROLE rol_operador_academico NOLOGIN;
    END IF;

    -- Usuarios con acceso (LOGIN)
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'usr_analista') THEN
        CREATE ROLE usr_analista WITH LOGIN PASSWORD 'Analista_2026!';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'usr_coordinador') THEN
        CREATE ROLE usr_coordinador WITH LOGIN PASSWORD 'Coordinador_2026!';
    END IF;
END;
$$;

-- Asignar membresía de roles
GRANT rol_consulta_academico TO usr_analista;
GRANT rol_operador_academico TO usr_coordinador;

-- Permisos de conexión y uso de esquema
GRANT CONNECT ON DATABASE gestion_academica TO rol_consulta_academico, rol_operador_academico;
GRANT USAGE ON SCHEMA academico TO rol_consulta_academico, rol_operador_academico;

-- Perfil 1: Analista (solo lectura sobre tablas, vistas, vista materializada y funciones)
GRANT SELECT ON ALL TABLES IN SCHEMA academico TO rol_consulta_academico;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA academico TO rol_consulta_academico;

-- Perfil 2: Operador / Coordinador (operación controlada sin borrado masivo ni alteración de auditoría)
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA academico TO rol_operador_academico;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA academico TO rol_operador_academico;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA academico TO rol_operador_academico;
GRANT EXECUTE ON ALL PROCEDURES IN SCHEMA academico TO rol_operador_academico;

-- Principio de menor privilegio: nadie con rol operativo puede modificar o borrar la auditoría
REVOKE UPDATE, DELETE, TRUNCATE ON academico.auditoria FROM rol_operador_academico;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON ALL TABLES IN SCHEMA academico FROM rol_consulta_academico;

\echo '--- Auditoría de privilegios por rol (information_schema.role_table_grants) ---'
SELECT
    grantee AS rol,
    table_name AS objeto,
    STRING_AGG(privilege_type, ', ' ORDER BY privilege_type) AS privilegios
FROM information_schema.role_table_grants
WHERE table_schema = 'academico'
  AND grantee IN ('rol_consulta_academico', 'rol_operador_academico')
GROUP BY grantee, table_name
ORDER BY grantee, table_name;