-- ============================================================================
-- 05_datos_prueba.sql
-- Carga de datos semilla con casos normales, empates, nulos e incompletos
-- PostgreSQL 16 - Esquema: academico
-- ============================================================================

SET TIME ZONE 'America/Bogota';
SET search_path TO academico, public;

BEGIN;

-- Limpieza controlada para garantizar IDs determinísticos al re-ejecutar
TRUNCATE TABLE
    academico.calificaciones,
    academico.actividades,
    academico.matriculas,
    academico.grupos,
    academico.periodos,
    academico.programa_cursos,
    academico.cursos,
    academico.docentes,
    academico.estudiantes,
    academico.programas,
    academico.sedes,
    academico.auditoria
RESTART IDENTITY CASCADE;

-- ============================================================================
-- 1. SEDES (4 sedes en 3 ciudades distintas; 2 sedes sin programas activos)
-- ============================================================================
INSERT INTO academico.sedes (nombre, ciudad, estado) VALUES
('Sede Principal',  'Bucaramanga',   'activa'),   -- id 1 (programas activos y grupos abiertos)
('Sede Cañaveral',  'Floridablanca', 'activa'),   -- id 2 (programas activos y grupos abiertos)
('Sede Provenza',   'Bucaramanga',   'activa'),   -- id 3 (ciudad repetida; solo programa inactivo)
('Sede Guatiguará', 'Piedecuesta',   'activa');   -- id 4 (sin programas ni estudiantes)

-- ============================================================================
-- 2. PROGRAMAS (5 programas; 1 sin estudiantes y 1 inactivo)
-- ============================================================================
INSERT INTO academico.programas (nombre, estado, sede_id) VALUES
('Ingeniería de Sistemas',               'activo',   1), -- id 1 (4 est. activos + 1 inactivo)
('Tecnología en Desarrollo de Software', 'activo',   2), -- id 2 (4 est. activos -> EMPATE con id 1)
('Administración de Empresas',           'activo',   1), -- id 3 (2 est. activos)
('Diseño Digital',                       'activo',   2), -- id 4 (0 estudiantes)
('Contaduría Nocturna',                  'inactivo', 3); -- id 5 (inactivo en Sede 3)

-- ============================================================================
-- 3. CURSOS (8 cursos; créditos variados y 2 cursos sin grupos)
-- ============================================================================
INSERT INTO academico.cursos (codigo, nombre, creditos, estado) VALUES
('BD-101',  'Bases de Datos I',                 4, 'activo'), -- id 1 (ofertado en todos los cerrados)
('PRG-102', 'Programación Orientada a Objetos', 4, 'activo'), -- id 2 (ofertado en todos los cerrados)
('MAT-103', 'Cálculo Diferencial',              5, 'activo'), -- id 3 (compartido por 3 programas)
('EST-201', 'Estadística Aplicada',             3, 'activo'), -- id 4
('ING-202', 'Arquitectura de Software',         5, 'activo'), -- id 5
('ADM-105', 'Gestión de Proyectos',             3, 'activo'), -- id 6
('UX-301',  'Diseño de Interfaces',             2, 'activo'), -- id 7 (sin grupos)
('IA-401',  'Inteligencia Artificial',          5, 'activo'); -- id 8 (sin grupos; desempata por código)

-- ============================================================================
-- 4. PROGRAMA_CURSOS (varios cursos pertenecen a más de un programa)
-- ============================================================================
INSERT INTO academico.programa_cursos (programa_id, curso_id) VALUES
-- Programa 1: Ingeniería de Sistemas
(1, 1), (1, 2), (1, 3), (1, 5), (1, 8),
-- Programa 2: Tecnología en Desarrollo de Software
(2, 1), (2, 2), (2, 3), (2, 7),
-- Programa 3: Administración de Empresas
(3, 3), (3, 4), (3, 6),
-- Programa 4: Diseño Digital
(4, 7);

-- ============================================================================
-- 5. DOCENTES (4 activos, 1 inactivo; Docente 4 sin grupos en 2026-2)
-- ============================================================================
INSERT INTO academico.docentes (documento, nombres, apellidos, correo, estado, fecha_vinculacion) VALUES
('DOC001', 'Carlos',  'Mendoza', 'carlos.mendoza@institucion.edu.co',  'activo',   '2021-02-15'), -- id 1 (Sede 1 y Sede 2)
('DOC002', 'Laura',   'Gómez',   'laura.gomez@institucion.edu.co',     'activo',   '2022-07-01'), -- id 2 (solo Sede 1)
('DOC003', 'Andrés',  'Rojas',   'andres.rojas@institucion.edu.co',    'activo',   '2023-01-20'), -- id 3 (solo Sede 2)
('DOC004', 'Sofía',   'Vargas',  'sofia.vargas@institucion.edu.co',    'activo',   '2024-08-10'), -- id 4 (activo sin grupos)
('DOC005', 'Ricardo', 'Pinto',   'ricardo.pinto@institucion.edu.co',   'inactivo', '2019-03-05'); -- id 5 (inactivo)

-- ============================================================================
-- 6. ESTUDIANTES (11 estudiantes; 2 sin correo, 1 inactivo)
-- ============================================================================
INSERT INTO academico.estudiantes (documento, nombres, apellidos, correo, telefono, estado, fecha_registro, programa_id) VALUES
-- Programa 1 (4 activos + 1 inactivo)
('1001', 'Ana',      'Álvarez',   'ana.alvarez@est.edu.co',      '3001110001', 'activo',   '2025-01-10', 1), -- id 1
('1002', 'Bruno',    'Benítez',   'bruno.benitez@est.edu.co',    '3001110002', 'activo',   '2025-01-11', 1), -- id 2
('1003', 'Camila',   'Castro',    NULL,                          '3001110003', 'activo',   '2025-01-12', 1), -- id 3 (sin correo)
('1004', 'Diego',    'Duarte',    'diego.duarte@est.edu.co',     '3001110004', 'activo',   '2025-07-05', 1), -- id 4 (sin confirmadas en abierto)
('1005', 'Elena',    'Estrada',   'elena.estrada@est.edu.co',    '3001110005', 'inactivo', '2025-01-15', 1), -- id 5 (inactivo)
-- Programa 2 (4 activos -> empate con Programa 1)
('1006', 'Felipe',   'Fuentes',   'felipe.fuentes@est.edu.co',   '3001110006', 'activo',   '2025-01-10', 2), -- id 6
('1007', 'Gabriela', 'Gutiérrez', 'gabriela.guti@est.edu.co',    '3001110007', 'activo',   '2025-01-14', 2), -- id 7
('1008', 'Héctor',   'Herrera',   NULL,                          '3001110008', 'activo',   '2025-07-06', 2), -- id 8 (sin correo)
('1009', 'Isabel',   'Ibarra',    'isabel.ibarra@est.edu.co',    '3001110009', 'activo',   '2026-07-15', 2), -- id 9 (solo pendiente en abierto)
-- Programa 3 (2 activos)
('1010', 'Javier',   'Jiménez',   'javier.jimenez@est.edu.co',   '3001110010', 'activo',   '2025-07-08', 3), -- id 10
('1011', 'Karen',    'Kuri',      'karen.kuri@est.edu.co',       '3001110011', 'activo',   '2026-07-20', 3); -- id 11 (cancelada + pendiente en abierto)

-- ============================================================================
-- 7. PERÍODOS
-- Nota: 2025-1 y 2025-2 inician 'abierto' para cargar historial respetando
-- los triggers de integridad y luego se cierran formalmente al final del bloque.
-- ============================================================================
INSERT INTO academico.periodos (nombre, fecha_inicio, fecha_fin, estado) VALUES
('2025-1', '2025-01-20', '2025-06-15', 'abierto'),     -- id 1 (se cerrará al final)
('2025-2', '2025-07-20', '2025-12-10', 'abierto'),     -- id 2 (se cerrará al final)
('2026-2', '2026-08-01', '2026-12-20', 'abierto'),     -- id 3 (período abierto actual)
('2027-1', '2027-01-25', '2027-06-15', 'planificado'); -- id 4 (período planificado)

-- ============================================================================
-- 8. GRUPOS (13 grupos: 5 históricos, 7 en período abierto, 1 planificado)
-- ============================================================================
INSERT INTO academico.grupos (codigo, curso_id, periodo_id, sede_id, docente_id, cupo, estado) VALUES
-- Período 1 (2025-1)
('BD-G1',  1, 1, 1, 1, 3, 'abierto'), -- id 1  (luego cerrado)
('PRG-G1', 2, 1, 2, 2, 4, 'abierto'), -- id 2  (luego cerrado)
-- Período 2 (2025-2)
('BD-G1',  1, 2, 1, 1, 4, 'abierto'), -- id 3  (luego cerrado)
('PRG-G1', 2, 2, 2, 3, 3, 'abierto'), -- id 4  (luego cerrado)
('MAT-G1', 3, 2, 1, 2, 4, 'abierto'), -- id 5  (luego cerrado)
-- Período 3 (2026-2 - abierto)
('BD-G1',  1, 3, 1, 1, 4, 'abierto'), -- id 6  (Sede 1, Doc 1, 4/4 = 100% lleno)
('PRG-G1', 2, 3, 2, 1, 2, 'abierto'), -- id 7  (Sede 2, Doc 1, 2/2 = 100% lleno -> EMPATE; pesos 70%)
('MAT-G1', 3, 3, 1, 2, 5, 'abierto'), -- id 8  (Sede 1, Doc 2, 3/5 = 60%)
('ING-G1', 5, 3, 1, 2, 3, 'abierto'), -- id 9  (Sede 1, Doc 2, 2/3 = 66.67%; SIN actividades)
('EST-G1', 4, 3, 2, NULL, 5, 'abierto'), -- id 10 (Sede 2, SIN docente, 1/5 = 20%; 1 act. activa + 1 inactiva)
('ADM-G1', 6, 3, 2, 3, 4, 'abierto'), -- id 11 (Sede 2, Doc 3, 0/4 confirmadas)
('BD-G2',  1, 3, 2, NULL, 5, 'abierto'), -- id 12 (se marcará cancelado -> genera auditoría)
-- Período 4 (2027-1 - planificado)
('BD-G1',  1, 4, 1, 1, 5, 'abierto'); -- id 13 (en período planificado)

-- ============================================================================
-- 9. MATRÍCULAS (históricas + período abierto con confirmadas, pendientes, canceladas)
-- ============================================================================
INSERT INTO academico.matriculas (estudiante_id, grupo_id, fecha_matricula, estado) VALUES
-- Período 2025-1 (G1: 3/3, G2: 2/4)
(1, 1, '2025-01-22 09:00:00-05', 'confirmada'), -- id 1
(2, 1, '2025-01-22 10:30:00-05', 'confirmada'), -- id 2
(6, 1, '2025-01-23 11:00:00-05', 'confirmada'), -- id 3
(1, 2, '2025-01-24 08:15:00-05', 'confirmada'), -- id 4
(7, 2, '2025-01-24 14:00:00-05', 'confirmada'), -- id 5
-- Período 2025-2 (G3: 3/4, G4: 2/3, G5: 2/4)
(3, 3, '2025-07-22 09:00:00-05', 'confirmada'), -- id 6
(7, 3, '2025-07-22 15:00:00-05', 'confirmada'), -- id 7
(8, 3, '2025-07-23 10:00:00-05', 'confirmada'), -- id 8
(2, 4, '2025-07-24 08:30:00-05', 'confirmada'), -- id 9
(6, 4, '2025-07-25 11:20:00-05', 'confirmada'), -- id 10
(1, 5, '2025-07-25 16:00:00-05', 'confirmada'), -- id 11
(10,5, '2025-07-26 09:45:00-05', 'confirmada'), -- id 12
-- Período 2026-2 (abierto)
-- G6 (BD-G1, cupo 4 -> 4 confirmadas; 2 en la misma fecha para acumulado 3.15)
(1, 6, '2026-08-05 08:00:00-05', 'confirmada'), -- id 13 (Prog 1)
(2, 6, '2026-08-05 14:30:00-05', 'confirmada'), -- id 14 (Prog 1)
(3, 6, '2026-08-06 09:15:00-05', 'confirmada'), -- id 15 (Prog 1)
(6, 6, '2026-08-08 11:00:00-05', 'confirmada'), -- id 16 (Prog 2)
-- G7 (PRG-G1, cupo 2 -> 2 confirmadas, 1 pendiente, 1 cancelada)
(7, 7, '2026-08-05 10:00:00-05', 'confirmada'), -- id 17
(8, 7, '2026-08-06 16:00:00-05', 'confirmada'), -- id 18
(9, 7, '2026-08-07 09:00:00-05', 'pendiente'),  -- id 19
(6, 7, '2026-08-04 12:00:00-05', 'cancelada'),  -- id 20
-- G8 (MAT-G1, cupo 5 -> 3 confirmadas)
(1, 8, '2026-08-06 08:30:00-05', 'confirmada'), -- id 21
(8, 8, '2026-08-07 10:00:00-05', 'confirmada'), -- id 22
(10,8, '2026-08-09 15:00:00-05', 'confirmada'), -- id 23
-- G9 (ING-G1, cupo 3 -> 2 confirmadas, sin actividades)
(2, 9, '2026-08-07 11:00:00-05', 'confirmada'), -- id 24
(3, 9, '2026-08-08 13:00:00-05', 'confirmada'), -- id 25
-- G10 (EST-G1, cupo 5, sin docente -> 1 confirmada, 1 cancelada)
(10,10,'2026-08-08 09:00:00-05', 'confirmada'), -- id 26
(11,10,'2026-08-08 10:00:00-05', 'cancelada'),  -- id 27
-- G11 (ADM-G1, cupo 4 -> 0 confirmadas, 1 pendiente)
(11,11,'2026-08-10 14:00:00-05', 'pendiente');  -- id 28

-- ============================================================================
-- 10. ACTIVIDADES
-- ============================================================================
INSERT INTO academico.actividades (grupo_id, nombre, fecha, peso, estado) VALUES
-- G1 (2025-1 BD-G1): suma 100%
(1, 'Parcial 1',      '2025-03-15', 40.00, 'activa'),   -- id 1
(1, 'Proyecto Final', '2025-05-30', 60.00, 'activa'),   -- id 2
-- G2 (2025-1 PRG-G1): suma 100%
(2, 'Parcial 1',      '2025-03-20', 50.00, 'activa'),   -- id 3
(2, 'Examen Final',   '2025-06-02', 50.00, 'activa'),   -- id 4
-- G3 (2025-2 BD-G1): suma 100%
(3, 'Parcial 1',      '2025-09-15', 40.00, 'activa'),   -- id 5
(3, 'Proyecto Final', '2025-11-28', 60.00, 'activa'),   -- id 6
-- G4 (2025-2 PRG-G1): suma 100%
(4, 'Parcial 1',      '2025-09-18', 50.00, 'activa'),   -- id 7
(4, 'Examen Final',   '2025-11-29', 50.00, 'activa'),   -- id 8
-- G5 (2025-2 MAT-G1): suma 100%
(5, 'Parcial 1',      '2025-09-22', 50.00, 'activa'),   -- id 9
(5, 'Examen Final',   '2025-12-01', 50.00, 'activa'),   -- id 10
-- G6 (2026-2 BD-G1): suma 100% (3 actividades)
(6, 'Parcial 1',      '2026-09-15', 30.00, 'activa'),   -- id 11
(6, 'Taller SQL',     '2026-10-20', 30.00, 'activa'),   -- id 12
(6, 'Examen Final',   '2026-11-20', 40.00, 'activa'),   -- id 13
-- G7 (2026-2 PRG-G1): suma 70% (incompleto)
(7, 'Quiz 1',         '2026-09-18', 30.00, 'activa'),   -- id 14
(7, 'Proyecto',       '2026-11-05', 40.00, 'activa'),   -- id 15
-- G8 (2026-2 MAT-G1): suma 100%
(8, 'Parcial 1',      '2026-09-25', 50.00, 'activa'),   -- id 16
(8, 'Examen Final',   '2026-11-22', 50.00, 'activa'),   -- id 17
-- G10 (2026-2 EST-G1): 1 activa (50%) + 1 inactiva (50%) -> activas suman 50%
(10, 'Taller 1',      '2026-09-30', 50.00, 'activa'),   -- id 18
(10, 'Quiz Anulado',  '2026-10-15', 50.00, 'inactiva'); -- id 19

-- ============================================================================
-- 11. CALIFICACIONES
-- ============================================================================
INSERT INTO academico.calificaciones (matricula_id, actividad_id, nota, fecha_registro) VALUES
-- G1 (2025-1 BD-G1): Est 1 = 4.50, Est 2 = 4.50 (empate), Est 6 = 2.40 -> aprob 66.67%
(1, 1, 4.50, '2025-03-16 10:00:00-05'), (1, 2, 4.50, '2025-06-01 18:00:00-05'),
(2, 1, 4.50, '2025-03-16 10:05:00-05'), (2, 2, 4.50, '2025-06-01 18:05:00-05'),
(3, 1, 2.40, '2025-03-16 10:10:00-05'), (3, 2, 2.40, '2025-06-01 18:10:00-05'),
-- G2 (2025-1 PRG-G1): Est 1 = 3.80, Est 7 = 2.50 -> aprob 50.00%
(4, 3, 3.60, '2025-03-21 09:00:00-05'), (4, 4, 4.00, '2025-06-03 17:00:00-05'),
(5, 3, 2.50, '2025-03-21 09:10:00-05'), (5, 4, 2.50, '2025-06-03 17:10:00-05'),
-- G3 (2025-2 BD-G1): Est 3 = 4.20, Est 7 = 3.50, Est 8 = 3.00 (límite exacto) -> aprob 100.00%
(6, 5, 4.20, '2025-09-16 11:00:00-05'), (6, 6, 4.20, '2025-11-30 16:00:00-05'),
(7, 5, 3.50, '2025-09-16 11:05:00-05'), (7, 6, 3.50, '2025-11-30 16:05:00-05'),
(8, 5, 3.00, '2025-09-16 11:10:00-05'), (8, 6, 3.00, '2025-11-30 16:10:00-05'),
-- G4 (2025-2 PRG-G1): Est 2 = 2.80, Est 6 = 2.90 -> aprob 0.00%
(9, 7, 2.80, '2025-09-19 10:00:00-05'), (9, 8, 2.80, '2025-12-01 15:00:00-05'),
(10,7, 2.90, '2025-09-19 10:15:00-05'), (10,8, 2.90, '2025-12-01 15:15:00-05'),
-- G5 (2025-2 MAT-G1): Est 1 = 4.00, Est 10 = 3.60 -> aprob 100.00%
(11,9, 4.00, '2025-09-23 09:00:00-05'), (11,10,4.00, '2025-12-02 14:00:00-05'),
(12,9, 3.60, '2025-09-23 09:20:00-05'), (12,10,3.60, '2025-12-02 14:20:00-05'),
-- G6 (2026-2 BD-G1):
--   Est 1 (mat 13) = 4.35 y Est 2 (mat 14) = 4.35 (EMPATE en ranking 3.13 y EMPATE en fecha más reciente 3.21)
--   Est 3 (mat 15) = 2.35 (reprobada)
--   Est 6 (mat 16) = falta Examen Final (actividad 13) -> NULL / sin información completa
(13, 11, 4.50, '2026-09-16 10:00:00-05'),
(13, 12, 4.00, '2026-10-21 10:00:00-05'),
(13, 13, 4.50, '2026-11-20 18:00:00-05'),
(14, 11, 4.50, '2026-09-16 10:05:00-05'),
(14, 12, 4.00, '2026-10-21 10:05:00-05'),
(14, 13, 4.50, '2026-11-20 18:00:00-05'),
(15, 11, 2.00, '2026-09-16 10:10:00-05'),
(15, 12, 2.50, '2026-10-21 10:10:00-05'),
(15, 13, 2.50, '2026-11-20 17:30:00-05'),
(16, 11, 4.00, '2026-09-16 10:15:00-05'),
(16, 12, 3.50, '2026-10-21 10:15:00-05'),
-- G7 (2026-2 PRG-G1, pesos suman 70%): Est 7 con 2 notas, Est 8 le falta actividad 15
(17, 14, 4.00, '2026-09-19 09:00:00-05'),
(17, 15, 4.50, '2026-11-06 16:00:00-05'),
(18, 14, 3.50, '2026-09-19 09:30:00-05'),
-- G8 (2026-2 MAT-G1, pesos suman 100%): promedio menor al de G6 para probar 3.11
(21, 16, 5.00, '2026-09-26 08:00:00-05'), (21, 17, 4.60, '2026-11-23 19:00:00-05'), -- 4.80
(22, 16, 3.20, '2026-09-26 08:10:00-05'), (22, 17, 3.40, '2026-11-23 19:05:00-05'), -- 3.30
(23, 16, 2.00, '2026-09-26 08:20:00-05'), (23, 17, 2.40, '2026-11-23 19:10:00-05'), -- 2.20
-- G10 (2026-2 EST-G1, solo actividad 18 activa = 50%)
(26, 18, 4.00, '2026-10-01 11:00:00-05');

-- ============================================================================
-- 12. CIERRE DE GRUPOS Y PERÍODOS HISTÓRICOS + CANCELACIÓN DE GRUPO 12
-- Usa sp_cerrar_grupo (bloque 5.13) y dispara trg_15 en auditoria.
-- ============================================================================
CALL academico.sp_cerrar_grupo(1);
CALL academico.sp_cerrar_grupo(2);
CALL academico.sp_cerrar_grupo(3);
CALL academico.sp_cerrar_grupo(4);
CALL academico.sp_cerrar_grupo(5);

UPDATE academico.periodos SET estado = 'cerrado' WHERE id IN (1, 2);
UPDATE academico.grupos   SET estado = 'cancelado' WHERE id = 12;

COMMIT;