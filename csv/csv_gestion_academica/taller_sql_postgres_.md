# Solución Completa de Código SQL y PL/pgSQL — Gestión Académica (PostgreSQL)

Este documento reúne el **código completo, probado y comentado** de la base de datos `gestion_academica` (esquema `academico`, PostgreSQL 16), cubriendo el modelo físico DDL y los **106 ejercicios** de los 7 bloques del examen.

---

## 0. Creación de la Base de Datos y Modelo Físico (DDL)

* **Función / Lógica:** Crea la base de datos con zona horaria `America/Bogota`, el esquema `academico`, las **12 tablas normalizadas hasta 4NF** con claves primarias, foráneas (`ON DELETE RESTRICT`), restricciones `UNIQUE` y `CHECK`, y los índices base.

```sql
-- Ejecutar conectado a una base administrativa (ej. bkddb o postgres)
CREATE DATABASE gestion_academica;
ALTER DATABASE gestion_academica SET timezone TO 'America/Bogota';

-- Conectarse a gestion_academica y ejecutar:
SET TIME ZONE 'America/Bogota';
CREATE SCHEMA IF NOT EXISTS academico;
SET search_path TO academico, public;

CREATE TABLE sedes (
    id      INTEGER GENERATED ALWAYS AS IDENTITY,
    nombre  VARCHAR(100) NOT NULL,
    ciudad  VARCHAR(80)  NOT NULL,
    estado  VARCHAR(20)  NOT NULL DEFAULT 'activa',
    CONSTRAINT pk_sedes PRIMARY KEY (id),
    CONSTRAINT uq_sedes_nombre_ciudad UNIQUE (nombre, ciudad),
    CONSTRAINT ck_sedes_estado CHECK (estado IN ('activa', 'inactiva'))
);

CREATE TABLE programas (
    id      INTEGER GENERATED ALWAYS AS IDENTITY,
    nombre  VARCHAR(120) NOT NULL,
    estado  VARCHAR(20)  NOT NULL DEFAULT 'activo',
    sede_id INTEGER      NOT NULL,
    CONSTRAINT pk_programas PRIMARY KEY (id),
    CONSTRAINT fk_programas_sede FOREIGN KEY (sede_id)
        REFERENCES sedes (id) ON DELETE RESTRICT,
    CONSTRAINT uq_programas_nombre_sede UNIQUE (nombre, sede_id),
    CONSTRAINT ck_programas_estado CHECK (estado IN ('activo', 'inactivo'))
);

CREATE TABLE estudiantes (
    id              INTEGER GENERATED ALWAYS AS IDENTITY,
    documento       VARCHAR(30)  NOT NULL,
    nombres         VARCHAR(80)  NOT NULL,
    apellidos       VARCHAR(80)  NOT NULL,
    correo          VARCHAR(120),
    telefono        VARCHAR(30),
    estado          VARCHAR(20)  NOT NULL DEFAULT 'activo',
    fecha_registro  DATE         NOT NULL DEFAULT CURRENT_DATE,
    programa_id     INTEGER      NOT NULL,
    CONSTRAINT pk_estudiantes PRIMARY KEY (id),
    CONSTRAINT uq_estudiantes_documento UNIQUE (documento),
    CONSTRAINT uq_estudiantes_correo UNIQUE (correo),
    CONSTRAINT fk_estudiantes_programa FOREIGN KEY (programa_id)
        REFERENCES programas (id) ON DELETE RESTRICT,
    CONSTRAINT ck_estudiantes_estado CHECK (estado IN ('activo', 'inactivo'))
);

CREATE TABLE docentes (
    id                INTEGER GENERATED ALWAYS AS IDENTITY,
    documento         VARCHAR(30)  NOT NULL,
    nombres           VARCHAR(80)  NOT NULL,
    apellidos         VARCHAR(80)  NOT NULL,
    correo            VARCHAR(120) NOT NULL,
    estado            VARCHAR(20)  NOT NULL DEFAULT 'activo',
    fecha_vinculacion DATE         NOT NULL DEFAULT CURRENT_DATE,
    CONSTRAINT pk_docentes PRIMARY KEY (id),
    CONSTRAINT uq_docentes_documento UNIQUE (documento),
    CONSTRAINT uq_docentes_correo UNIQUE (correo),
    CONSTRAINT ck_docentes_estado CHECK (estado IN ('activo', 'inactivo'))
);

CREATE TABLE cursos (
    id       INTEGER GENERATED ALWAYS AS IDENTITY,
    codigo   VARCHAR(20)  NOT NULL,
    nombre   VARCHAR(120) NOT NULL,
    creditos INTEGER      NOT NULL,
    estado   VARCHAR(20)  NOT NULL DEFAULT 'activo',
    CONSTRAINT pk_cursos PRIMARY KEY (id),
    CONSTRAINT uq_cursos_codigo UNIQUE (codigo),
    CONSTRAINT ck_cursos_creditos CHECK (creditos > 0),
    CONSTRAINT ck_cursos_estado CHECK (estado IN ('activo', 'inactivo'))
);

CREATE TABLE programa_cursos (
    id          INTEGER GENERATED ALWAYS AS IDENTITY,
    programa_id INTEGER NOT NULL,
    curso_id    INTEGER NOT NULL,
    CONSTRAINT pk_programa_cursos PRIMARY KEY (id),
    CONSTRAINT fk_programa_cursos_programa FOREIGN KEY (programa_id)
        REFERENCES programas (id) ON DELETE RESTRICT,
    CONSTRAINT fk_programa_cursos_curso FOREIGN KEY (curso_id)
        REFERENCES cursos (id) ON DELETE RESTRICT,
    CONSTRAINT uq_programa_cursos UNIQUE (programa_id, curso_id)
);

CREATE TABLE periodos (
    id           INTEGER GENERATED ALWAYS AS IDENTITY,
    nombre       VARCHAR(50) NOT NULL,
    fecha_inicio DATE        NOT NULL,
    fecha_fin    DATE        NOT NULL,
    estado       VARCHAR(20) NOT NULL DEFAULT 'planificado',
    CONSTRAINT pk_periodos PRIMARY KEY (id),
    CONSTRAINT uq_periodos_nombre UNIQUE (nombre),
    CONSTRAINT ck_periodos_fechas CHECK (fecha_fin > fecha_inicio),
    CONSTRAINT ck_periodos_estado CHECK (estado IN ('planificado', 'abierto', 'cerrado'))
);

CREATE TABLE grupos (
    id         INTEGER GENERATED ALWAYS AS IDENTITY,
    codigo     VARCHAR(20) NOT NULL,
    curso_id   INTEGER     NOT NULL,
    periodo_id INTEGER     NOT NULL,
    sede_id    INTEGER     NOT NULL,
    docente_id INTEGER,
    cupo       INTEGER     NOT NULL,
    estado     VARCHAR(20) NOT NULL DEFAULT 'abierto',
    CONSTRAINT pk_grupos PRIMARY KEY (id),
    CONSTRAINT fk_grupos_curso FOREIGN KEY (curso_id)
        REFERENCES cursos (id) ON DELETE RESTRICT,
    CONSTRAINT fk_grupos_periodo FOREIGN KEY (periodo_id)
        REFERENCES periodos (id) ON DELETE RESTRICT,
    CONSTRAINT fk_grupos_sede FOREIGN KEY (sede_id)
        REFERENCES sedes (id) ON DELETE RESTRICT,
    CONSTRAINT fk_grupos_docente FOREIGN KEY (docente_id)
        REFERENCES docentes (id) ON DELETE RESTRICT,
    CONSTRAINT uq_grupos_curso_periodo_codigo UNIQUE (curso_id, periodo_id, codigo),
    CONSTRAINT ck_grupos_cupo CHECK (cupo > 0),
    CONSTRAINT ck_grupos_estado CHECK (estado IN ('abierto', 'cerrado', 'cancelado'))
);

CREATE TABLE matriculas (
    id              INTEGER GENERATED ALWAYS AS IDENTITY,
    estudiante_id   INTEGER     NOT NULL,
    grupo_id        INTEGER     NOT NULL,
    fecha_matricula TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    estado          VARCHAR(20) NOT NULL DEFAULT 'pendiente',
    CONSTRAINT pk_matriculas PRIMARY KEY (id),
    CONSTRAINT fk_matriculas_estudiante FOREIGN KEY (estudiante_id)
        REFERENCES estudiantes (id) ON DELETE RESTRICT,
    CONSTRAINT fk_matriculas_grupo FOREIGN KEY (grupo_id)
        REFERENCES grupos (id) ON DELETE RESTRICT,
    CONSTRAINT uq_matriculas_estudiante_grupo UNIQUE (estudiante_id, grupo_id),
    CONSTRAINT ck_matriculas_estado CHECK (estado IN ('pendiente', 'confirmada', 'cancelada'))
);

CREATE TABLE actividades (
    id       INTEGER GENERATED ALWAYS AS IDENTITY,
    grupo_id INTEGER       NOT NULL,
    nombre   VARCHAR(100)  NOT NULL,
    fecha    DATE          NOT NULL,
    peso     NUMERIC(5, 2) NOT NULL,
    estado   VARCHAR(20)   NOT NULL DEFAULT 'activa',
    CONSTRAINT pk_actividades PRIMARY KEY (id),
    CONSTRAINT fk_actividades_grupo FOREIGN KEY (grupo_id)
        REFERENCES grupos (id) ON DELETE RESTRICT,
    CONSTRAINT ck_actividades_peso CHECK (peso > 0 AND peso <= 100),
    CONSTRAINT ck_actividades_estado CHECK (estado IN ('activa', 'inactiva'))
);

CREATE TABLE calificaciones (
    id             INTEGER GENERATED ALWAYS AS IDENTITY,
    matricula_id   INTEGER       NOT NULL,
    actividad_id   INTEGER       NOT NULL,
    nota           NUMERIC(4, 2) NOT NULL,
    fecha_registro TIMESTAMPTZ   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_calificaciones PRIMARY KEY (id),
    CONSTRAINT fk_calificaciones_matricula FOREIGN KEY (matricula_id)
        REFERENCES matriculas (id) ON DELETE RESTRICT,
    CONSTRAINT fk_calificaciones_actividad FOREIGN KEY (actividad_id)
        REFERENCES actividades (id) ON DELETE RESTRICT,
    CONSTRAINT uq_calificaciones_matricula_actividad UNIQUE (matricula_id, actividad_id),
    CONSTRAINT ck_calificaciones_nota CHECK (nota >= 0 AND nota <= 5)
);

CREATE TABLE auditoria (
    id             INTEGER GENERATED ALWAYS AS IDENTITY,
    tabla          VARCHAR(60) NOT NULL,
    operacion      VARCHAR(10) NOT NULL,
    registro_id    INTEGER     NOT NULL,
    valor_anterior JSONB,
    valor_nuevo    JSONB,
    usuario        TEXT        NOT NULL DEFAULT CURRENT_USER,
    fecha          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_auditoria PRIMARY KEY (id),
    CONSTRAINT ck_auditoria_operacion CHECK (operacion IN ('INSERT', 'UPDATE', 'DELETE'))
);

-- Índices base sobre llaves foráneas y filtros frecuentes
CREATE INDEX idx_programas_sede        ON programas (sede_id);
CREATE INDEX idx_estudiantes_programa  ON estudiantes (programa_id);
CREATE INDEX idx_estudiantes_estado    ON estudiantes (estado);
CREATE INDEX idx_prog_cursos_curso     ON programa_cursos (curso_id);
CREATE INDEX idx_grupos_periodo        ON grupos (periodo_id);
CREATE INDEX idx_grupos_sede           ON grupos (sede_id);
CREATE INDEX idx_grupos_docente        ON grupos (docente_id);
CREATE INDEX idx_matriculas_grupo_est  ON matriculas (grupo_id, estado);
CREATE INDEX idx_actividades_grupo_est ON actividades (grupo_id, estado);
CREATE INDEX idx_calif_actividad       ON calificaciones (actividad_id);
CREATE INDEX idx_auditoria_tabla_fecha ON auditoria (tabla, fecha);
```

---

## Bloque 1: Consultas SQL Básicas (15 ejercicios)

### 1.1 Todos los registros de `estudiantes`
```sql
SELECT * FROM academico.estudiantes ORDER BY id;
```

### 1.2 Nombre, apellido y correo de todos los docentes
```sql
SELECT nombres, apellidos, correo FROM academico.docentes ORDER BY apellidos, nombres;
```

### 1.3 Estudiantes activos ordenados por apellido y nombre
```sql
SELECT id, documento, apellidos, nombres, correo, programa_id
FROM academico.estudiantes
WHERE estado = 'activo'
ORDER BY apellidos ASC, nombres ASC;
```

### 1.4 Estudiantes sin correo registrado
```sql
SELECT id, documento, nombres, apellidos, programa_id
FROM academico.estudiantes
WHERE correo IS NULL
ORDER BY id;
```

### 1.5 Programas cuyo nombre contenga una palabra sin distinguir mayúsculas
```sql
SELECT id, nombre, estado, sede_id
FROM academico.programas
WHERE nombre ILIKE '%sistemas%'
ORDER BY nombre;
```

### 1.6 Sedes en orden alfabético por ciudad y nombre
```sql
SELECT id, ciudad, nombre, estado
FROM academico.sedes
ORDER BY ciudad ASC, nombre ASC;
```

### 1.7 Cursos entre dos cantidades de créditos (incluidos extremos)
```sql
SELECT id, codigo, nombre, creditos, estado
FROM academico.cursos
WHERE creditos BETWEEN 3 AND 4
ORDER BY creditos, codigo;
```

### 1.8 Cursos cuyo código pertenezca a una lista de tres códigos
```sql
SELECT id, codigo, nombre, creditos
FROM academico.cursos
WHERE codigo IN ('BD-101', 'MAT-103', 'IA-401')
ORDER BY codigo;
```

### 1.9 Docentes vinculados durante un intervalo de fechas
```sql
SELECT id, documento, nombres, apellidos, fecha_vinculacion, estado
FROM academico.docentes
WHERE fecha_vinculacion BETWEEN DATE '2021-01-01' AND DATE '2023-12-31'
ORDER BY fecha_vinculacion;
```

### 1.10 Estudiantes de un programa identificado por clave primaria
```sql
SELECT id, documento, nombres, apellidos, estado
FROM academico.estudiantes
WHERE programa_id = 1
ORDER BY apellidos, nombres;
```

### 1.11 Períodos que se encuentren abiertos
```sql
SELECT id, nombre, fecha_inicio, fecha_fin, estado
FROM academico.periodos
WHERE estado = 'abierto'
ORDER BY fecha_inicio;
```

### 1.12 Grupos abiertos con cupo igual o superior a un valor indicado
```sql
SELECT id, codigo, curso_id, periodo_id, sede_id, cupo, estado
FROM academico.grupos
WHERE estado = 'abierto' AND cupo >= 4
ORDER BY cupo DESC, id;
```

### 1.13 Ciudades diferentes en las que existen sedes
```sql
SELECT DISTINCT ciudad FROM academico.sedes ORDER BY ciudad;
```

### 1.14 Matrículas en un rango de fechas (estudiante, grupo y estado)
```sql
SELECT id, estudiante_id, grupo_id, fecha_matricula, estado
FROM academico.matriculas
WHERE fecha_matricula::date BETWEEN DATE '2026-08-05' AND DATE '2026-08-08'
  AND estado <> 'cancelada'
ORDER BY fecha_matricula;
```

### 1.15 Cinco cursos con más créditos usando código como desempate
```sql
SELECT id, codigo, nombre, creditos
FROM academico.cursos
ORDER BY creditos DESC, codigo ASC
LIMIT 5;
```

---

## Bloque 2: Consultas SQL Intermedias (20 ejercicios)

### 2.1 Cada estudiante con su programa y sede
```sql
SELECT e.id AS estudiante_id, e.documento, e.nombres || ' ' || e.apellidos AS estudiante,
       p.nombre AS programa, s.nombre AS sede, s.ciudad
FROM academico.estudiantes e
JOIN academico.programas p ON p.id = e.programa_id
JOIN academico.sedes s     ON s.id = p.sede_id
ORDER BY e.apellidos, e.nombres;
```

### 2.2 Grupos con nombre de curso y docente (incluye grupos sin docente)
```sql
SELECT g.id AS grupo_id, g.codigo AS codigo_grupo, c.nombre AS curso,
       COALESCE(d.nombres || ' ' || d.apellidos, 'Sin docente asignado') AS docente, g.estado
FROM academico.grupos g
JOIN academico.cursos c        ON c.id = g.curso_id
LEFT JOIN academico.docentes d ON d.id = g.docente_id
ORDER BY g.id;
```

### 2.3 Cursos que pertenecen a cada programa
```sql
SELECT p.id AS programa_id, p.nombre AS programa, c.codigo AS codigo_curso, c.nombre AS curso, c.creditos
FROM academico.programas p
JOIN academico.programa_cursos pc ON pc.programa_id = p.id
JOIN academico.cursos c           ON c.id = pc.curso_id
ORDER BY p.nombre, c.codigo;
```

### 2.4 Matrículas confirmadas con estudiante, curso, grupo y período
```sql
SELECT m.id AS matricula_id, e.nombres || ' ' || e.apellidos AS estudiante,
       c.codigo || ' - ' || c.nombre AS curso, g.codigo AS grupo, pe.nombre AS periodo, m.fecha_matricula
FROM academico.matriculas m
JOIN academico.estudiantes e ON e.id = m.estudiante_id
JOIN academico.grupos g      ON g.id = m.grupo_id
JOIN academico.cursos c      ON c.id = g.curso_id
JOIN academico.periodos pe   ON pe.id = g.periodo_id
WHERE m.estado = 'confirmada'
ORDER BY pe.fecha_inicio, c.codigo, g.codigo, e.apellidos;
```

### 2.5 Cantidad de estudiantes por programa (incluidos programas sin estudiantes)
```sql
SELECT p.id AS programa_id, p.nombre AS programa, COUNT(e.id) AS total_estudiantes
FROM academico.programas p
LEFT JOIN academico.estudiantes e ON e.programa_id = p.id
GROUP BY p.id, p.nombre
ORDER BY total_estudiantes DESC, p.nombre;
```

### 2.6 Programas con más de N estudiantes activos
```sql
SELECT p.id AS programa_id, p.nombre AS programa, COUNT(e.id) AS estudiantes_activos
FROM academico.programas p
JOIN academico.estudiantes e ON e.programa_id = p.id AND e.estado = 'activo'
GROUP BY p.id, p.nombre
HAVING COUNT(e.id) > 2
ORDER BY estudiantes_activos DESC, p.nombre;
```

### 2.7 Grupos ofrecidos por cada curso (incluidos cursos sin grupos)
```sql
SELECT c.id AS curso_id, c.codigo, c.nombre, COUNT(g.id) AS total_grupos
FROM academico.cursos c
LEFT JOIN academico.grupos g ON g.curso_id = c.id
GROUP BY c.id, c.codigo, c.nombre
ORDER BY total_grupos DESC, c.codigo;
```

### 2.8 Docentes y cantidad de grupos en un período indicado (incluye sin grupos)
```sql
SELECT d.id AS docente_id,
       d.nombres || ' ' || d.apellidos AS docente,
       d.estado,
       COUNT(g.id) AS grupos_en_periodo
FROM academico.docentes d
LEFT JOIN (
    SELECT gr.id, gr.docente_id
    FROM academico.grupos gr
    JOIN academico.periodos pe ON pe.id = gr.periodo_id
    WHERE pe.nombre = '2026-2'
) g ON g.docente_id = d.id
GROUP BY d.id, d.nombres, d.apellidos, d.estado
ORDER BY grupos_en_periodo DESC, d.apellidos;
```

### 2.9 Cantidad de matrículas confirmadas por grupo (incluye sin confirmadas)
```sql
SELECT g.id AS grupo_id, pe.nombre AS periodo, c.codigo AS curso, g.codigo AS grupo,
       COUNT(m.id) AS matriculas_confirmadas
FROM academico.grupos g
JOIN academico.cursos c    ON c.id = g.curso_id
JOIN academico.periodos pe ON pe.id = g.periodo_id
LEFT JOIN academico.matriculas m ON m.grupo_id = g.id AND m.estado = 'confirmada'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo
ORDER BY g.id;
```

### 2.10 Grupos cuya ocupación confirmada sea igual a su cupo
```sql
SELECT g.id AS grupo_id, pe.nombre AS periodo, c.codigo AS curso, g.codigo AS grupo,
       g.cupo, COUNT(m.id) AS matriculas_confirmadas
FROM academico.grupos g
JOIN academico.cursos c    ON c.id = g.curso_id
JOIN academico.periodos pe ON pe.id = g.periodo_id
LEFT JOIN academico.matriculas m ON m.grupo_id = g.id AND m.estado = 'confirmada'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo, g.cupo
HAVING COUNT(m.id) = g.cupo
ORDER BY g.id;
```

### 2.11 Estudiantes sin matrículas confirmadas en un período indicado
```sql
SELECT e.id AS estudiante_id,
       e.documento,
       e.nombres || ' ' || e.apellidos AS estudiante,
       e.estado
FROM academico.estudiantes e
WHERE NOT EXISTS (
    SELECT 1
    FROM academico.matriculas m
    JOIN academico.grupos g    ON g.id = m.grupo_id
    JOIN academico.periodos pe ON pe.id = g.periodo_id
    WHERE m.estudiante_id = e.id
      AND m.estado = 'confirmada'
      AND pe.nombre = '2026-2'
)
ORDER BY e.apellidos, e.nombres;
```

### 2.12 Cursos que no han sido ofertados en ningún grupo
```sql
SELECT c.id AS curso_id, c.codigo, c.nombre, c.creditos
FROM academico.cursos c
LEFT JOIN academico.grupos g ON g.curso_id = c.id
WHERE g.id IS NULL
ORDER BY c.codigo;
```

### 2.13 Matrículas pendientes, confirmadas y canceladas por período en columnas
```sql
SELECT pe.id AS periodo_id, pe.nombre AS periodo,
       COUNT(CASE WHEN m.estado = 'pendiente'  THEN 1 END) AS pendientes,
       COUNT(CASE WHEN m.estado = 'confirmada' THEN 1 END) AS confirmadas,
       COUNT(CASE WHEN m.estado = 'cancelada'  THEN 1 END) AS canceladas
FROM academico.periodos pe
LEFT JOIN academico.grupos g     ON g.periodo_id = pe.id
LEFT JOIN academico.matriculas m ON m.grupo_id = g.id
GROUP BY pe.id, pe.nombre, pe.fecha_inicio
ORDER BY pe.fecha_inicio;
```

### 2.14 Grupos con cupo, matrículas confirmadas y cupos disponibles
```sql
SELECT g.id AS grupo_id, pe.nombre AS periodo, c.codigo AS curso, g.codigo AS grupo,
       g.cupo, COUNT(m.id) AS matriculas_confirmadas, g.cupo - COUNT(m.id) AS cupos_disponibles
FROM academico.grupos g
JOIN academico.cursos c    ON c.id = g.curso_id
JOIN academico.periodos pe ON pe.id = g.periodo_id
LEFT JOIN academico.matriculas m ON m.grupo_id = g.id AND m.estado = 'confirmada'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo, g.cupo
ORDER BY g.id;
```

### 2.15 Cantidad de actividades activas y suma de pesos por grupo
```sql
SELECT g.id AS grupo_id, pe.nombre AS periodo, c.codigo AS curso, g.codigo AS grupo,
       COUNT(a.id) AS actividades_activas, COALESCE(SUM(a.peso), 0.00) AS suma_pesos
FROM academico.grupos g
JOIN academico.cursos c    ON c.id = g.curso_id
JOIN academico.periodos pe ON pe.id = g.periodo_id
LEFT JOIN academico.actividades a ON a.grupo_id = g.id AND a.estado = 'activa'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo
ORDER BY g.id;
```

### 2.16 Actividades de un grupo con cantidad de calificaciones registradas
```sql
SELECT a.id AS actividad_id,
       a.nombre AS actividad,
       a.fecha,
       a.peso,
       a.estado,
       COUNT(ca.id) AS calificaciones_registradas
FROM academico.actividades a
JOIN academico.grupos g    ON g.id = a.grupo_id
JOIN academico.cursos c    ON c.id = g.curso_id
JOIN academico.periodos pe ON pe.id = g.periodo_id
LEFT JOIN academico.calificaciones ca ON ca.actividad_id = a.id
WHERE pe.nombre = '2026-2'
  AND c.codigo = 'BD-101'
  AND g.codigo = 'BD-G1'
GROUP BY a.id, a.nombre, a.fecha, a.peso, a.estado
ORDER BY a.fecha, a.id;
```

### 2.17 Sedes que no tengan programas activos
```sql
SELECT s.id AS sede_id, s.nombre AS sede, s.ciudad, s.estado
FROM academico.sedes s
WHERE NOT EXISTS (
    SELECT 1 FROM academico.programas p WHERE p.sede_id = s.id AND p.estado = 'activo'
)
ORDER BY s.id;
```

### 2.18 Programas y estudiantes distintos por sede (sin duplicados)
```sql
SELECT s.id AS sede_id, s.nombre AS sede, s.ciudad,
       COUNT(DISTINCT p.id) AS total_programas,
       COUNT(DISTINCT e.id) AS total_estudiantes
FROM academico.sedes s
LEFT JOIN academico.programas p   ON p.sede_id = s.id
LEFT JOIN academico.estudiantes e ON e.programa_id = p.id
GROUP BY s.id, s.nombre, s.ciudad
ORDER BY s.id;
```

### 2.19 Grupos en los que se haya matriculado un estudiante y estado
```sql
SELECT e.documento,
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
WHERE e.documento = '1006'
  AND m.estado <> 'cancelada'
ORDER BY pe.fecha_inicio, c.codigo;
```

### 2.20 Cursos que pertenecen a más de un programa
```sql
SELECT c.id AS curso_id, c.codigo, c.nombre, COUNT(pc.programa_id) AS cantidad_programas
FROM academico.cursos c
JOIN academico.programa_cursos pc ON pc.curso_id = c.id
GROUP BY c.id, c.codigo, c.nombre
HAVING COUNT(pc.programa_id) > 1
ORDER BY cantidad_programas DESC, c.codigo;
```

---

## Bloque 3: Consultas SQL Avanzadas (25 ejercicios)

### 3.1 Programa con más estudiantes activos (con empates)
```sql
WITH conteo_programas AS (
    SELECT p.id AS programa_id, p.nombre AS programa, COUNT(e.id) AS estudiantes_activos,
           RANK() OVER (ORDER BY COUNT(e.id) DESC) AS puesto
    FROM academico.programas p
    LEFT JOIN academico.estudiantes e ON e.programa_id = p.id AND e.estado = 'activo'
    GROUP BY p.id, p.nombre
)
SELECT programa_id, programa, estudiantes_activos
FROM conteo_programas WHERE puesto = 1 ORDER BY programa;
```

### 3.2 Grupos con ocupación confirmada superior al promedio de su período
```sql
WITH ocupacion_grupo AS (
    SELECT g.id AS grupo_id, g.periodo_id, pe.nombre AS periodo, c.codigo AS curso, g.codigo AS grupo, g.cupo,
           COUNT(m.id) AS matriculas_confirmadas
    FROM academico.grupos g
    JOIN academico.periodos pe ON pe.id = g.periodo_id
    JOIN academico.cursos c    ON c.id = g.curso_id
    LEFT JOIN academico.matriculas m ON m.grupo_id = g.id AND m.estado = 'confirmada'
    GROUP BY g.id, g.periodo_id, pe.nombre, c.codigo, g.codigo, g.cupo
),
con_promedio AS (
    SELECT *, ROUND(AVG(matriculas_confirmadas) OVER (PARTITION BY periodo_id), 2) AS promedio_periodo
    FROM ocupacion_grupo
)
SELECT grupo_id, periodo, curso, grupo, cupo, matriculas_confirmadas, promedio_periodo
FROM con_promedio
WHERE matriculas_confirmadas > promedio_periodo
ORDER BY periodo, matriculas_confirmadas DESC, grupo_id;
```

### 3.3 Estudiantes activos sin matrículas confirmadas en ningún período abierto
```sql
SELECT e.id AS estudiante_id, e.documento, e.nombres || ' ' || e.apellidos AS estudiante, p.nombre AS programa
FROM academico.estudiantes e
JOIN academico.programas p ON p.id = e.programa_id
WHERE e.estado = 'activo'
  AND NOT EXISTS (
      SELECT 1 FROM academico.matriculas m
      JOIN academico.grupos g    ON g.id = m.grupo_id
      JOIN academico.periodos pe ON pe.id = g.periodo_id
      WHERE m.estudiante_id = e.id AND m.estado = 'confirmada' AND pe.estado = 'abierto'
  )
ORDER BY e.apellidos, e.nombres;
```

### 3.4 Docentes que orientan grupos en todas las sedes con grupos abiertos
```sql
WITH sedes_con_grupos_abiertos AS (
    SELECT DISTINCT sede_id FROM academico.grupos WHERE estado = 'abierto'
)
SELECT d.id AS docente_id, d.nombres || ' ' || d.apellidos AS docente, COUNT(DISTINCT g.sede_id) AS sedes_cubiertas
FROM academico.docentes d
JOIN academico.grupos g
    ON g.docente_id = d.id AND g.estado = 'abierto'
   AND g.sede_id IN (SELECT sede_id FROM sedes_con_grupos_abiertos)
GROUP BY d.id, d.nombres, d.apellidos
HAVING (SELECT COUNT(*) FROM sedes_con_grupos_abiertos) > 0
   AND COUNT(DISTINCT g.sede_id) = (SELECT COUNT(*) FROM sedes_con_grupos_abiertos)
ORDER BY d.apellidos, d.nombres;
```

### 3.5 Cursos ofertados en todos los períodos cerrados
```sql
WITH periodos_cerrados AS (
    SELECT id AS periodo_id FROM academico.periodos WHERE estado = 'cerrado'
)
SELECT c.id AS curso_id, c.codigo, c.nombre, COUNT(DISTINCT g.periodo_id) AS periodos_cerrados_ofertados
FROM academico.cursos c
JOIN academico.grupos g ON g.curso_id = c.id AND g.periodo_id IN (SELECT periodo_id FROM periodos_cerrados)
GROUP BY c.id, c.codigo, c.nombre
HAVING (SELECT COUNT(*) FROM periodos_cerrados) > 0
   AND COUNT(DISTINCT g.periodo_id) = (SELECT COUNT(*) FROM periodos_cerrados)
ORDER BY c.codigo;
```

### 3.6 Estudiantes distintos con al menos una matrícula confirmada por período y programa
```sql
SELECT pe.nombre AS periodo, p.nombre AS programa, COUNT(DISTINCT m.estudiante_id) AS estudiantes_distintos_confirmados
FROM academico.matriculas m
JOIN academico.estudiantes e ON e.id = m.estudiante_id
JOIN academico.programas p   ON p.id = e.programa_id
JOIN academico.grupos g      ON g.id = m.grupo_id
JOIN academico.periodos pe   ON pe.id = g.periodo_id
WHERE m.estado = 'confirmada'
GROUP BY pe.id, pe.nombre, pe.fecha_inicio, p.id, p.nombre
ORDER BY pe.fecha_inicio, p.nombre;
```

### 3.7 Matrículas pendientes, confirmadas y canceladas por programa en columnas
```sql
SELECT p.id AS programa_id, p.nombre AS programa,
       COUNT(CASE WHEN m.estado = 'pendiente'  THEN 1 END) AS pendientes,
       COUNT(CASE WHEN m.estado = 'confirmada' THEN 1 END) AS confirmadas,
       COUNT(CASE WHEN m.estado = 'cancelada'  THEN 1 END) AS canceladas
FROM academico.programas p
LEFT JOIN academico.estudiantes e ON e.programa_id = p.id
LEFT JOIN academico.matriculas m  ON m.estudiante_id = e.id
GROUP BY p.id, p.nombre
ORDER BY p.id;
```

### 3.8 Porcentaje de ocupación y cupos disponibles por grupo
```sql
SELECT g.id AS grupo_id, pe.nombre AS periodo, c.codigo AS curso, g.codigo AS grupo,
       g.cupo, COUNT(m.id) AS confirmadas, g.cupo - COUNT(m.id) AS cupos_disponibles,
       ROUND((COUNT(m.id)::NUMERIC / g.cupo) * 100, 2) AS porcentaje_ocupacion
FROM academico.grupos g
JOIN academico.periodos pe ON pe.id = g.periodo_id
JOIN academico.cursos c    ON c.id = g.curso_id
LEFT JOIN academico.matriculas m ON m.grupo_id = g.id AND m.estado = 'confirmada'
GROUP BY g.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, g.cupo
ORDER BY pe.fecha_inicio, porcentaje_ocupacion DESC, g.id;
```

### 3.9 Grupo con mayor porcentaje de ocupación en cada período (con empates)
```sql
WITH ocupacion AS (
    SELECT g.id AS grupo_id, g.periodo_id, pe.nombre AS periodo, pe.fecha_inicio,
           c.codigo AS curso, g.codigo AS grupo, g.cupo, COUNT(m.id) AS confirmadas,
           ROUND((COUNT(m.id)::NUMERIC / g.cupo) * 100, 2) AS porcentaje_ocupacion
    FROM academico.grupos g
    JOIN academico.periodos pe ON pe.id = g.periodo_id
    JOIN academico.cursos c    ON c.id = g.curso_id
    LEFT JOIN academico.matriculas m ON m.grupo_id = g.id AND m.estado = 'confirmada'
    GROUP BY g.id, g.periodo_id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, g.cupo
),
ranking AS (
    SELECT *, RANK() OVER (PARTITION BY periodo_id ORDER BY porcentaje_ocupacion DESC) AS puesto
    FROM ocupacion
)
SELECT periodo, grupo_id, curso, grupo, cupo, confirmadas, porcentaje_ocupacion
FROM ranking WHERE puesto = 1 ORDER BY fecha_inicio, grupo_id;
```

### 3.10 Nota final ponderada de cada matrícula confirmada según reglas
```sql
SELECT m.id AS matricula_id, pe.nombre AS periodo, c.codigo AS curso, g.codigo AS grupo,
       e.nombres || ' ' || e.apellidos AS estudiante,
       CASE WHEN COUNT(a.id) > 0 AND COALESCE(SUM(a.peso), 0) = 100 AND COUNT(ca.id) = COUNT(a.id)
            THEN ROUND(SUM(ca.nota * a.peso / 100.0), 2) ELSE NULL END AS nota_final
FROM academico.matriculas m
JOIN academico.estudiantes e ON e.id = m.estudiante_id
JOIN academico.grupos g      ON g.id = m.grupo_id
JOIN academico.cursos c      ON c.id = g.curso_id
JOIN academico.periodos pe   ON pe.id = g.periodo_id
LEFT JOIN academico.actividades a     ON a.grupo_id = g.id AND a.estado = 'activa'
LEFT JOIN academico.calificaciones ca ON ca.matricula_id = m.id AND ca.actividad_id = a.id
WHERE m.estado = 'confirmada'
GROUP BY m.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, e.nombres, e.apellidos
ORDER BY pe.fecha_inicio, c.codigo, g.codigo, e.apellidos;
```

### 3.11 Grupos cuyo promedio de notas completas es inferior al promedio de su período
```sql
WITH notas_completas AS (
    SELECT m.id AS matricula_id, g.id AS grupo_id, g.periodo_id,
           pe.nombre AS periodo, pe.fecha_inicio, c.codigo AS curso, g.codigo AS grupo,
           CASE WHEN COUNT(a.id) > 0 AND COALESCE(SUM(a.peso), 0) = 100 AND COUNT(ca.id) = COUNT(a.id)
                THEN ROUND(SUM(ca.nota * a.peso / 100.0), 2) ELSE NULL END AS nota_final
    FROM academico.matriculas m
    JOIN academico.grupos g    ON g.id = m.grupo_id
    JOIN academico.cursos c    ON c.id = g.curso_id
    JOIN academico.periodos pe ON pe.id = g.periodo_id
    LEFT JOIN academico.actividades a     ON a.grupo_id = g.id AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca ON ca.matricula_id = m.id AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
    GROUP BY m.id, g.id, g.periodo_id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo
),
prom_periodo AS (
    SELECT periodo_id, ROUND(AVG(nota_final), 2) AS promedio_periodo
    FROM notas_completas WHERE nota_final IS NOT NULL GROUP BY periodo_id
),
prom_grupo AS (
    SELECT grupo_id, periodo_id, periodo, fecha_inicio, curso, grupo,
           ROUND(AVG(nota_final), 2) AS promedio_grupo, COUNT(nota_final) AS notas_completas_grupo
    FROM notas_completas WHERE nota_final IS NOT NULL
    GROUP BY grupo_id, periodo_id, periodo, fecha_inicio, curso, grupo
)
SELECT pg.periodo, pg.grupo_id, pg.curso, pg.grupo, pg.notas_completas_grupo, pg.promedio_grupo, pp.promedio_periodo
FROM prom_grupo pg JOIN prom_periodo pp ON pp.periodo_id = pg.periodo_id
WHERE pg.promedio_grupo < pp.promedio_periodo
ORDER BY pg.fecha_inicio, pg.promedio_grupo;
```

### 3.12 Clasificación de cada matrícula confirmada según su nota final
```sql
WITH notas AS (
    SELECT m.id AS matricula_id,
           pe.nombre AS periodo,
           pe.fecha_inicio,
           c.codigo AS curso_codigo,
           g.codigo AS grupo_codigo,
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
        ON a.grupo_id = g.id AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca
        ON ca.matricula_id = m.id AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
    GROUP BY m.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, e.nombres, e.apellidos
)
SELECT matricula_id,
       periodo,
       curso_codigo,
       grupo_codigo,
       estudiante,
       nota_final,
       CASE
           WHEN nota_final IS NULL THEN 'sin información completa'
           WHEN nota_final >= 3.0  THEN 'aprobada'
           ELSE 'reprobada'
       END AS clasificacion
FROM notas
ORDER BY fecha_inicio, curso_codigo, grupo_codigo, estudiante;
```

### 3.13 Ranking de estudiantes por nota final dentro de cada grupo (con empates)
```sql
WITH notas AS (
    SELECT m.id AS matricula_id,
           g.id AS grupo_id,
           pe.nombre AS periodo,
           pe.fecha_inicio,
           c.codigo AS curso_codigo,
           g.codigo AS grupo_codigo,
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
        ON a.grupo_id = g.id AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca
        ON ca.matricula_id = m.id AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
    GROUP BY m.id, g.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, e.nombres, e.apellidos
)
SELECT periodo,
       grupo_id,
       curso_codigo,
       grupo_codigo,
       estudiante,
       nota_final,
       RANK() OVER (PARTITION BY grupo_id ORDER BY nota_final DESC) AS puesto_grupo
FROM notas
WHERE nota_final IS NOT NULL
ORDER BY fecha_inicio, grupo_id, puesto_grupo, estudiante;
```

### 3.14 Nota final completa y diferencia frente al promedio del grupo
```sql
WITH notas AS (
    SELECT m.id AS matricula_id,
           g.id AS grupo_id,
           pe.nombre AS periodo,
           pe.fecha_inicio,
           c.codigo AS curso_codigo,
           g.codigo AS grupo_codigo,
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
        ON a.grupo_id = g.id AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca
        ON ca.matricula_id = m.id AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
    GROUP BY m.id, g.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, e.nombres, e.apellidos
)
SELECT periodo,
       grupo_id,
       curso_codigo,
       grupo_codigo,
       estudiante,
       nota_final,
       ROUND(AVG(nota_final) OVER (PARTITION BY grupo_id), 2) AS promedio_grupo,
       ROUND(nota_final - AVG(nota_final) OVER (PARTITION BY grupo_id), 2) AS diferencia_vs_promedio
FROM notas
WHERE nota_final IS NOT NULL
ORDER BY fecha_inicio, grupo_id, nota_final DESC, estudiante;
```

### 3.15 Acumulado de matrículas confirmadas por grupo y fecha
```sql
WITH diarias AS (
    SELECT g.id AS grupo_id, pe.nombre AS periodo, c.codigo AS curso, g.codigo AS grupo,
           m.fecha_matricula::date AS fecha_dia, COUNT(*) AS matriculas_dia
    FROM academico.matriculas m
    JOIN academico.grupos g    ON g.id = m.grupo_id
    JOIN academico.cursos c    ON c.id = g.curso_id
    JOIN academico.periodos pe ON pe.id = g.periodo_id
    WHERE m.estado = 'confirmada'
    GROUP BY g.id, pe.nombre, c.codigo, g.codigo, m.fecha_matricula::date
)
SELECT grupo_id, periodo, curso, grupo, fecha_dia, matriculas_dia,
       SUM(matriculas_dia) OVER (
           PARTITION BY grupo_id ORDER BY fecha_dia
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS acumulado_confirmadas
FROM diarias ORDER BY grupo_id, fecha_dia;
```

### 3.16 Pares de estudiantes distintos del mismo programa en el mismo grupo
```sql
SELECT pe.nombre AS periodo, g.id AS grupo_id, c.codigo AS curso, g.codigo AS grupo, p.nombre AS programa,
       e1.nombres || ' ' || e1.apellidos AS estudiante_1,
       e2.nombres || ' ' || e2.apellidos AS estudiante_2
FROM academico.matriculas m1
JOIN academico.matriculas m2
    ON m1.grupo_id = m2.grupo_id AND m1.estudiante_id < m2.estudiante_id
   AND m1.estado = 'confirmada' AND m2.estado = 'confirmada'
JOIN academico.estudiantes e1 ON e1.id = m1.estudiante_id
JOIN academico.estudiantes e2 ON e2.id = m2.estudiante_id
JOIN academico.programas p    ON p.id = e1.programa_id
JOIN academico.grupos g       ON g.id = m1.grupo_id
JOIN academico.cursos c       ON c.id = g.curso_id
JOIN academico.periodos pe    ON pe.id = g.periodo_id
WHERE e1.programa_id = e2.programa_id
ORDER BY pe.fecha_inicio, g.id, estudiante_1, estudiante_2;
```

### 3.17 Docentes con más grupos que el promedio por docente activo en un período
```sql
WITH carga_docentes AS (
    SELECT d.id AS docente_id,
           d.nombres || ' ' || d.apellidos AS docente,
           COUNT(g.id) AS cantidad_grupos
    FROM academico.docentes d
    LEFT JOIN (
        SELECT gr.id, gr.docente_id
        FROM academico.grupos gr
        JOIN academico.periodos pe ON pe.id = gr.periodo_id
        WHERE pe.nombre = '2026-2'
    ) g ON g.docente_id = d.id
    WHERE d.estado = 'activo'
    GROUP BY d.id, d.nombres, d.apellidos
),
con_promedio AS (
    SELECT *,
           ROUND(AVG(cantidad_grupos) OVER (), 2) AS promedio_docentes_activos
    FROM carga_docentes
)
SELECT docente_id, docente, cantidad_grupos, promedio_docentes_activos
FROM con_promedio
WHERE cantidad_grupos > promedio_docentes_activos
ORDER BY cantidad_grupos DESC, docente;
```

### 3.18 CTE de estudiantes activos por programa que superan el promedio general
```sql
WITH activos_por_programa AS (
    SELECT p.id AS programa_id, p.nombre AS programa, COUNT(e.id) AS estudiantes_activos
    FROM academico.programas p
    LEFT JOIN academico.estudiantes e ON e.programa_id = p.id AND e.estado = 'activo'
    GROUP BY p.id, p.nombre
)
SELECT programa_id, programa, estudiantes_activos,
       ROUND((SELECT AVG(estudiantes_activos) FROM activos_por_programa), 2) AS promedio_general
FROM activos_por_programa
WHERE estudiantes_activos > (SELECT AVG(estudiantes_activos) FROM activos_por_programa)
ORDER BY estudiantes_activos DESC, programa;
```

### 3.19 CTE independientes para consolidar estudiantes, cursos y grupos por programa
```sql
WITH cte_estudiantes AS (
    SELECT programa_id, COUNT(*) AS total_estudiantes FROM academico.estudiantes GROUP BY programa_id
),
cte_cursos AS (
    SELECT programa_id, COUNT(*) AS total_cursos FROM academico.programa_cursos GROUP BY programa_id
),
cte_grupos AS (
    SELECT pc.programa_id, COUNT(DISTINCT g.id) AS total_grupos
    FROM academico.programa_cursos pc
    JOIN academico.grupos g ON g.curso_id = pc.curso_id
    GROUP BY pc.programa_id
)
SELECT p.id AS programa_id, p.nombre AS programa,
       COALESCE(ce.total_estudiantes, 0) AS total_estudiantes,
       COALESCE(cc.total_cursos, 0)      AS total_cursos,
       COALESCE(cg.total_grupos, 0)      AS total_grupos
FROM academico.programas p
LEFT JOIN cte_estudiantes ce ON ce.programa_id = p.id
LEFT JOIN cte_cursos cc      ON cc.programa_id = p.id
LEFT JOIN cte_grupos cg      ON cg.programa_id = p.id
ORDER BY p.id;
```

### 3.20 Grupos cuyas actividades activas no suman 100 %
```sql
SELECT g.id AS grupo_id, pe.nombre AS periodo, c.codigo AS curso, g.codigo AS grupo, g.estado,
       COUNT(a.id) AS actividades_activas, COALESCE(SUM(a.peso), 0.00) AS suma_pesos_activos
FROM academico.grupos g
JOIN academico.periodos pe ON pe.id = g.periodo_id
JOIN academico.cursos c    ON c.id = g.curso_id
LEFT JOIN academico.actividades a ON a.grupo_id = g.id AND a.estado = 'activa'
GROUP BY g.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, g.estado
HAVING COALESCE(SUM(a.peso), 0) <> 100
ORDER BY pe.fecha_inicio, g.id;
```

### 3.21 Calificación registrada más recientemente por cada grupo (con empates)
```sql
WITH calif_ordenadas AS (
    SELECT g.id AS grupo_id, pe.nombre AS periodo, pe.fecha_inicio, c.codigo AS curso, g.codigo AS grupo,
           ca.id AS calificacion_id, e.nombres || ' ' || e.apellidos AS estudiante,
           a.nombre AS actividad, ca.nota, ca.fecha_registro,
           RANK() OVER (PARTITION BY g.id ORDER BY ca.fecha_registro DESC) AS puesto
    FROM academico.calificaciones ca
    JOIN academico.actividades a ON a.id = ca.actividad_id
    JOIN academico.matriculas m  ON m.id = ca.matricula_id
    JOIN academico.estudiantes e ON e.id = m.estudiante_id
    JOIN academico.grupos g      ON g.id = a.grupo_id
    JOIN academico.cursos c      ON c.id = g.curso_id
    JOIN academico.periodos pe   ON pe.id = g.periodo_id
)
SELECT periodo, grupo_id, curso, grupo, calificacion_id, estudiante, actividad, nota, fecha_registro
FROM calif_ordenadas WHERE puesto = 1 ORDER BY fecha_inicio, grupo_id, calificacion_id;
```

### 3.22 Matrículas confirmadas a las que les falta al menos una calificación activa
```sql
SELECT m.id AS matricula_id, pe.nombre AS periodo, c.codigo AS curso, g.codigo AS grupo,
       e.nombres || ' ' || e.apellidos AS estudiante, COUNT(a.id) AS cantidad_faltantes,
       STRING_AGG(a.nombre || ' (' || a.peso || '%)', ', ' ORDER BY a.fecha, a.id) AS actividades_faltantes
FROM academico.matriculas m
JOIN academico.estudiantes e ON e.id = m.estudiante_id
JOIN academico.grupos g      ON g.id = m.grupo_id
JOIN academico.cursos c      ON c.id = g.curso_id
JOIN academico.periodos pe   ON pe.id = g.periodo_id
JOIN academico.actividades a ON a.grupo_id = g.id AND a.estado = 'activa'
LEFT JOIN academico.calificaciones ca ON ca.matricula_id = m.id AND ca.actividad_id = a.id
WHERE m.estado = 'confirmada' AND ca.id IS NULL
GROUP BY m.id, pe.nombre, pe.fecha_inicio, c.codigo, g.codigo, e.nombres, e.apellidos
ORDER BY pe.fecha_inicio, c.codigo, g.codigo, estudiante;
```

### 3.23 Informe académico consolidado por grupo
```sql
WITH notas_por_matricula AS (
    SELECT m.id AS matricula_id,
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
        ON a.grupo_id = m.grupo_id AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca
        ON ca.matricula_id = m.id AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
    GROUP BY m.id, m.grupo_id
)
SELECT g.id AS grupo_id,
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
ORDER BY pe.fecha_inicio, g.id;nicio, c.codigo, g.codigo
ORDER BY pe.fecha_inicio, g.id;
```

### 3.24 Comparativa de tasa de aprobación por curso entre dos períodos
```sql
WITH parametros AS (
    SELECT '2025-1'::VARCHAR AS periodo_1, '2025-2'::VARCHAR AS periodo_2
),
notas_confirmadas AS (
    SELECT g.curso_id,
           pe.nombre AS periodo,
           m.id AS matricula_id,
           CASE
               WHEN COUNT(a.id) > 0
                AND COALESCE(SUM(a.peso), 0) = 100
                AND COUNT(ca.id) = COUNT(a.id)
               THEN ROUND(SUM(ca.nota * a.peso / 100.0), 2)
               ELSE NULL
           END AS nota_final
    FROM academico.matriculas m
    JOIN academico.grupos g    ON g.id = m.grupo_id
    JOIN academico.periodos pe ON pe.id = g.periodo_id
    CROSS JOIN parametros p
    LEFT JOIN academico.actividades a
        ON a.grupo_id = g.id AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca
        ON ca.matricula_id = m.id AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
      AND pe.nombre IN (p.periodo_1, p.periodo_2)
    GROUP BY g.curso_id, pe.nombre, m.id
),
tasas AS (
    SELECT curso_id,
           periodo,
           ROUND(
               COUNT(*) FILTER (WHERE nota_final >= 3.0) * 100.0
               / NULLIF(COUNT(nota_final), 0),
               2
           ) AS tasa_aprobacion
    FROM notas_confirmadas
    GROUP BY curso_id, periodo
)
SELECT c.id AS curso_id,
       c.codigo,
       c.nombre AS curso,
       t1.tasa_aprobacion AS tasa_periodo_1_pct,
       t2.tasa_aprobacion AS tasa_periodo_2_pct,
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
CROSS JOIN parametros p
LEFT JOIN tasas t1 ON t1.curso_id = c.id AND t1.periodo = p.periodo_1
LEFT JOIN tasas t2 ON t2.curso_id = c.id AND t2.periodo = p.periodo_2
ORDER BY c.codigo;
```

### 3.25 Vista consolidada por programa
```sql
CREATE OR REPLACE VIEW academico.vw_consolidado_programas AS
WITH cte_activos AS (
    SELECT programa_id, COUNT(*) AS estudiantes_activos
    FROM academico.estudiantes WHERE estado = 'activo' GROUP BY programa_id
),
cte_cursos AS (
    SELECT programa_id, COUNT(*) AS cursos_asociados
    FROM academico.programa_cursos GROUP BY programa_id
),
cte_grupos AS (
    SELECT pc.programa_id, COUNT(DISTINCT g.id) AS grupos_ofertados
    FROM academico.programa_cursos pc
    JOIN academico.grupos g ON g.curso_id = pc.curso_id
    GROUP BY pc.programa_id
)
SELECT p.id AS programa_id, p.nombre AS programa, p.estado,
       COALESCE(ca.estudiantes_activos, 0) AS estudiantes_activos,
       COALESCE(cc.cursos_asociados, 0)    AS cursos_asociados,
       COALESCE(cg.grupos_ofertados, 0)    AS grupos_ofertados
FROM academico.programas p
LEFT JOIN cte_activos ca ON ca.programa_id = p.id
LEFT JOIN cte_cursos cc  ON cc.programa_id = p.id
LEFT JOIN cte_grupos cg  ON cg.programa_id = p.id;
```

---

## Bloque 4: Vistas y Vistas Materializadas (8 ejercicios)

### 4.1 Vista `vw_estudiantes_programas`
```sql
CREATE OR REPLACE VIEW academico.vw_estudiantes_programas AS
SELECT e.id AS estudiante_id, e.documento, e.nombres, e.apellidos, e.correo, e.telefono,
       e.estado AS estado_estudiante, e.fecha_registro,
       p.id AS programa_id, p.nombre AS programa, p.estado AS estado_programa,
       s.id AS sede_id, s.nombre AS sede, s.ciudad
FROM academico.estudiantes e
JOIN academico.programas p ON p.id = e.programa_id
JOIN academico.sedes s     ON s.id = p.sede_id;
```

### 4.2 Vista de grupos con curso, período, sede y docente (incluye sin docente)
```sql
CREATE OR REPLACE VIEW academico.vw_grupos_detalle AS
SELECT g.id AS grupo_id, g.codigo AS grupo_codigo, g.cupo, g.estado AS estado_grupo,
       c.id AS curso_id, c.codigo AS curso_codigo, c.nombre AS curso_nombre, c.creditos,
       pe.id AS periodo_id, pe.nombre AS periodo_nombre, pe.estado AS estado_periodo,
       s.id AS sede_id, s.nombre AS sede_nombre, s.ciudad AS sede_ciudad,
       d.id AS docente_id, COALESCE(d.nombres || ' ' || d.apellidos, 'Sin docente asignado') AS docente_nombre
FROM academico.grupos g
JOIN academico.cursos c        ON c.id = g.curso_id
JOIN academico.periodos pe     ON pe.id = g.periodo_id
JOIN academico.sedes s         ON s.id = g.sede_id
LEFT JOIN academico.docentes d ON d.id = g.docente_id;
```

### 4.3 Vista de cupo, matrículas confirmadas y cupos disponibles por grupo
```sql
CREATE OR REPLACE VIEW academico.vw_grupos_cupos AS
SELECT g.id AS grupo_id, pe.nombre AS periodo, c.codigo AS curso_codigo, g.codigo AS grupo_codigo,
       g.cupo, COUNT(m.id) AS matriculas_confirmadas, g.cupo - COUNT(m.id) AS cupos_disponibles,
       ROUND((COUNT(m.id)::NUMERIC / g.cupo) * 100, 2) AS porcentaje_ocupacion
FROM academico.grupos g
JOIN academico.periodos pe ON pe.id = g.periodo_id
JOIN academico.cursos c    ON c.id = g.curso_id
LEFT JOIN academico.matriculas m ON m.grupo_id = g.id AND m.estado = 'confirmada'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo, g.cupo;
```

### 4.4 Vista de suma de pesos de actividades activas y si está completa
```sql
CREATE OR REPLACE VIEW academico.vw_grupos_pesos_actividades AS
SELECT g.id AS grupo_id, pe.nombre AS periodo, c.codigo AS curso_codigo, g.codigo AS grupo_codigo,
       COUNT(a.id) AS actividades_activas,
       COALESCE(SUM(a.peso), 0.00) AS suma_pesos_activos,
       (COALESCE(SUM(a.peso), 0.00) = 100.00) AS distribucion_completa
FROM academico.grupos g
JOIN academico.periodos pe ON pe.id = g.periodo_id
JOIN academico.cursos c    ON c.id = g.curso_id
LEFT JOIN academico.actividades a ON a.grupo_id = g.id AND a.estado = 'activa'
GROUP BY g.id, pe.nombre, c.codigo, g.codigo;
```

### 4.5 Vista con nota final y clasificación de cada matrícula confirmada
```sql
CREATE OR REPLACE VIEW academico.vw_notas_finales_confirmadas AS
WITH calculo AS (
    SELECT m.id AS matricula_id,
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
        ON a.grupo_id = g.id AND a.estado = 'activa'
    LEFT JOIN academico.calificaciones ca
        ON ca.matricula_id = m.id AND ca.actividad_id = a.id
    WHERE m.estado = 'confirmada'
    GROUP BY m.id, m.estudiante_id, e.documento, e.nombres, e.apellidos,
             g.id, pe.id, pe.nombre, c.codigo, g.codigo
)
SELECT *,
       CASE
           WHEN nota_final IS NULL THEN 'sin información completa'
           WHEN nota_final >= 3.0  THEN 'aprobada'
           ELSE 'reprobada'
       END::VARCHAR(30) AS clasificacion
FROM calculo;
```

### 4.6 Vista materializada de indicadores de ocupación y aprobación
```sql
DROP MATERIALIZED VIEW IF EXISTS academico.mv_indicadores_grupo_periodo;

CREATE MATERIALIZED VIEW academico.mv_indicadores_grupo_periodo AS
SELECT g.id AS grupo_id,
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
LEFT JOIN academico.vw_notas_finales_confirmadas n ON n.grupo_id = g.id
GROUP BY g.id, pe.id, pe.nombre, c.codigo, c.nombre, g.codigo, g.estado, g.cupo
WITH DATA;
```

### 4.7 Prueba de `REFRESH MATERIALIZED VIEW`
-- 1. Asegurar estado base (sin la calificación faltante)
DELETE FROM academico.calificaciones ca
USING academico.matriculas m, academico.estudiantes e, academico.actividades a,
      academico.grupos g, academico.cursos c, academico.periodos pe
WHERE ca.matricula_id = m.id
  AND ca.actividad_id = a.id
  AND m.estudiante_id = e.id
  AND m.grupo_id = g.id
  AND g.curso_id = c.id
  AND g.periodo_id = pe.id
  AND e.documento = '1006'
  AND pe.nombre = '2026-2'
  AND c.codigo = 'BD-101'
  AND g.codigo = 'BD-G1'
  AND a.nombre = 'Examen Final';

REFRESH MATERIALIZED VIEW academico.mv_indicadores_grupo_periodo;

-- 2. Registrar calificación de prueba (4.00)
INSERT INTO academico.calificaciones (matricula_id, actividad_id, nota, fecha_registro)
SELECT m.id, a.id, 4.00, CURRENT_TIMESTAMP
FROM academico.matriculas m
JOIN academico.estudiantes e ON e.id = m.estudiante_id
JOIN academico.grupos g      ON g.id = m.grupo_id
JOIN academico.cursos c      ON c.id = g.curso_id
JOIN academico.periodos pe   ON pe.id = g.periodo_id
JOIN academico.actividades a ON a.grupo_id = g.id
WHERE e.documento = '1006'
  AND pe.nombre = '2026-2'
  AND c.codigo = 'BD-101'
  AND g.codigo = 'BD-G1'
  AND a.nombre = 'Examen Final'
ON CONFLICT (matricula_id, actividad_id)
DO UPDATE SET nota = EXCLUDED.nota, fecha_registro = CURRENT_TIMESTAMP;

-- 3. ANTES de REFRESH (conserva 3 completas, 2 aprobados y 66.67%)
SELECT periodo, curso_codigo, grupo_codigo, notas_completas, aprobados, tasa_aprobacion_pct
FROM academico.mv_indicadores_grupo_periodo
WHERE periodo = '2026-2' AND curso_codigo = 'BD-101' AND grupo_codigo = 'BD-G1';

-- 4. Refrescar vista materializada
REFRESH MATERIALIZED VIEW academico.mv_indicadores_grupo_periodo;

-- 5. DESPUÉS de REFRESH (refleja 4 completas, 3 aprobados y 75.00%)
SELECT periodo, curso_codigo, grupo_codigo, notas_completas, aprobados, tasa_aprobacion_pct
FROM academico.mv_indicadores_grupo_periodo
WHERE periodo = '2026-2' AND curso_codigo = 'BD-101' AND grupo_codigo = 'BD-G1';

-- 6. Restaurar estado semilla original
DELETE FROM academico.calificaciones ca
USING academico.matriculas m, academico.estudiantes e, academico.actividades a,
      academico.grupos g, academico.cursos c, academico.periodos pe
WHERE ca.matricula_id = m.id
  AND ca.actividad_id = a.id
  AND m.estudiante_id = e.id
  AND m.grupo_id = g.id
  AND g.curso_id = c.id
  AND g.periodo_id = pe.id
  AND e.documento = '1006'
  AND pe.nombre = '2026-2'
  AND c.codigo = 'BD-101'
  AND g.codigo = 'BD-G1'
  AND a.nombre = 'Examen Final';

REFRESH MATERIALIZED VIEW academico.mv_indicadores_grupo_periodo;

### 4.8 Índices sobre la vista materializada y análisis con `EXPLAIN`
```sql
CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_indicadores_periodo_grupo
    ON academico.mv_indicadores_grupo_periodo (periodo_id, grupo_id);

CREATE INDEX IF NOT EXISTS idx_mv_indicadores_grupo
    ON academico.mv_indicadores_grupo_periodo (grupo_id);

ANALYZE academico.mv_indicadores_grupo_periodo;

EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM academico.mv_indicadores_grupo_periodo
WHERE periodo_id = (SELECT id FROM academico.periodos WHERE nombre = '2026-2')
  AND grupo_id   = (
      SELECT g.id
      FROM academico.grupos g
      JOIN academico.cursos c    ON c.id = g.curso_id
      JOIN academico.periodos pe ON pe.id = g.periodo_id
      WHERE pe.nombre = '2026-2' AND c.codigo = 'BD-101' AND g.codigo = 'BD-G1'
  );
```

---

## Bloque 5: Procedimientos Almacenados en PL/pgSQL (15 ejercicios)

### 5.1 Registrar estudiante (validando documento único y existencia de programa)
```sql
CREATE OR REPLACE PROCEDURE academico.sp_registrar_estudiante(
    p_documento VARCHAR(30), p_nombres VARCHAR(80), p_apellidos VARCHAR(80),
    p_programa_id INTEGER, p_correo VARCHAR(120) DEFAULT NULL, p_telefono VARCHAR(30) DEFAULT NULL
)
LANGUAGE plpgsql AS $$
DECLARE v_nuevo_id INTEGER;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.programas WHERE id = p_programa_id) THEN
        RAISE EXCEPTION 'El programa con id % no existe.', p_programa_id USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF EXISTS (SELECT 1 FROM academico.estudiantes WHERE documento = p_documento) THEN
        RAISE EXCEPTION 'Ya existe un estudiante registrado con el documento %.', p_documento USING ERRCODE = 'unique_violation';
    END IF;
    IF p_correo IS NOT NULL AND EXISTS (SELECT 1 FROM academico.estudiantes WHERE correo = p_correo) THEN
        RAISE EXCEPTION 'Ya existe un estudiante registrado con el correo %.', p_correo USING ERRCODE = 'unique_violation';
    END IF;

    INSERT INTO academico.estudiantes (documento, nombres, apellidos, correo, telefono, programa_id)
    VALUES (p_documento, p_nombres, p_apellidos, p_correo, p_telefono, p_programa_id)
    RETURNING id INTO v_nuevo_id;

    RAISE NOTICE 'Estudiante registrado exitosamente con id %.', v_nuevo_id;
END;
$$;
```

### 5.2 Registrar docente con documento único
```sql
CREATE OR REPLACE PROCEDURE academico.sp_registrar_docente(
    p_documento VARCHAR(30), p_nombres VARCHAR(80), p_apellidos VARCHAR(80),
    p_correo VARCHAR(120), p_fecha_vinculacion DATE DEFAULT CURRENT_DATE
)
LANGUAGE plpgsql AS $$
DECLARE v_nuevo_id INTEGER;
BEGIN
    IF EXISTS (SELECT 1 FROM academico.docentes WHERE documento = p_documento) THEN
        RAISE EXCEPTION 'Ya existe un docente registrado con el documento %.', p_documento USING ERRCODE = 'unique_violation';
    END IF;
    IF EXISTS (SELECT 1 FROM academico.docentes WHERE correo = p_correo) THEN
        RAISE EXCEPTION 'Ya existe un docente registrado con el correo %.', p_correo USING ERRCODE = 'unique_violation';
    END IF;

    INSERT INTO academico.docentes (documento, nombres, apellidos, correo, fecha_vinculacion)
    VALUES (p_documento, p_nombres, p_apellidos, p_correo, p_fecha_vinculacion)
    RETURNING id INTO v_nuevo_id;

    RAISE NOTICE 'Docente registrado exitosamente con id %.', v_nuevo_id;
END;
$$;
```

### 5.3 Crear grupo verificando curso, período, sede y cupo
```sql
CREATE OR REPLACE PROCEDURE academico.sp_crear_grupo(
    p_codigo VARCHAR(20), p_curso_id INTEGER, p_periodo_id INTEGER,
    p_sede_id INTEGER, p_cupo INTEGER, p_docente_id INTEGER DEFAULT NULL
)
LANGUAGE plpgsql AS $$
DECLARE v_nuevo_id INTEGER;
BEGIN
    IF p_cupo IS NULL OR p_cupo <= 0 THEN
        RAISE EXCEPTION 'El cupo del grupo debe ser un entero positivo (recibido: %).', p_cupo;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM academico.cursos WHERE id = p_curso_id) THEN
        RAISE EXCEPTION 'El curso con id % no existe.', p_curso_id USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM academico.periodos WHERE id = p_periodo_id) THEN
        RAISE EXCEPTION 'El período con id % no existe.', p_periodo_id USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM academico.sedes WHERE id = p_sede_id) THEN
        RAISE EXCEPTION 'La sede con id % no existe.', p_sede_id USING ERRCODE = 'foreign_key_violation';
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
```

### 5.4 Confirmar matrícula o reactivar cancelada (con bloqueo `FOR UPDATE` por último cupo)
```sql
CREATE OR REPLACE PROCEDURE academico.sp_confirmar_matricula(
    p_estudiante_id INTEGER, p_grupo_id INTEGER
)
LANGUAGE plpgsql AS $$
DECLARE
    v_est_estado VARCHAR(20); v_programa_id INTEGER; v_curso_id INTEGER;
    v_grupo_estado VARCHAR(20); v_periodo_estado VARCHAR(20);
    v_cupo INTEGER; v_confirmadas INTEGER; v_mat_id INTEGER; v_mat_estado VARCHAR(20);
BEGIN
    -- Bloqueo pesimista sobre la fila del grupo para serializar la competencia por el último cupo
    SELECT g.curso_id, g.estado, p.estado, g.cupo
    INTO v_curso_id, v_grupo_estado, v_periodo_estado, v_cupo
    FROM academico.grupos g JOIN academico.periodos p ON p.id = g.periodo_id
    WHERE g.id = p_grupo_id FOR UPDATE OF g;

    IF v_curso_id IS NULL THEN
        RAISE EXCEPTION 'El grupo con id % no existe.', p_grupo_id USING ERRCODE = 'foreign_key_violation';
    END IF;

    SELECT estado, programa_id INTO v_est_estado, v_programa_id
    FROM academico.estudiantes WHERE id = p_estudiante_id;

    IF v_est_estado IS NULL THEN
        RAISE EXCEPTION 'El estudiante con id % no existe.', p_estudiante_id USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF v_est_estado <> 'activo' THEN
        RAISE EXCEPTION 'El estudiante % no está activo (estado: %).', p_estudiante_id, v_est_estado;
    END IF;
    IF v_grupo_estado <> 'abierto' THEN
        RAISE EXCEPTION 'El grupo % no está abierto (estado: %).', p_grupo_id, v_grupo_estado;
    END IF;
    IF v_periodo_estado <> 'abierto' THEN
        RAISE EXCEPTION 'El período del grupo % no está abierto (estado: %).', p_grupo_id, v_periodo_estado;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM academico.programa_cursos WHERE programa_id = v_programa_id AND curso_id = v_curso_id) THEN
        RAISE EXCEPTION 'El curso (id %) del grupo % no pertenece al programa (id %) del estudiante %.',
            v_curso_id, p_grupo_id, v_programa_id, p_estudiante_id;
    END IF;

    SELECT id, estado INTO v_mat_id, v_mat_estado
    FROM academico.matriculas WHERE estudiante_id = p_estudiante_id AND grupo_id = p_grupo_id;

    IF v_mat_estado = 'confirmada' THEN
        RAISE EXCEPTION 'El estudiante % ya tiene una matrícula confirmada en el grupo %.', p_estudiante_id, p_grupo_id;
    END IF;

    SELECT COUNT(*)::INTEGER INTO v_confirmadas
    FROM academico.matriculas WHERE grupo_id = p_grupo_id AND estado = 'confirmada';

    IF v_confirmadas >= v_cupo THEN
        RAISE EXCEPTION 'No hay cupos disponibles en el grupo % (cupo: %, confirmadas: %).', p_grupo_id, v_cupo, v_confirmadas;
    END IF;

    IF v_mat_id IS NULL THEN
        INSERT INTO academico.matriculas (estudiante_id, grupo_id, fecha_matricula, estado)
        VALUES (p_estudiante_id, p_grupo_id, CURRENT_TIMESTAMP, 'confirmada')
        RETURNING id INTO v_mat_id;
        RAISE NOTICE 'Matrícula % creada y confirmada (estudiante %, grupo %).', v_mat_id, p_estudiante_id, p_grupo_id;
    ELSE
        UPDATE academico.matriculas SET estado = 'confirmada', fecha_matricula = CURRENT_TIMESTAMP WHERE id = v_mat_id;
        RAISE NOTICE 'Matrícula % reactivada/confirmada desde estado % (estudiante %, grupo %).', v_mat_id, v_mat_estado, p_estudiante_id, p_grupo_id;
    END IF;
END;
$$;
```

### 5.5 Cancelar matrícula conservando historial y liberando cupo
```sql
CREATE OR REPLACE PROCEDURE academico.sp_cancelar_matricula(p_matricula_id INTEGER)
LANGUAGE plpgsql AS $$
DECLARE v_estado VARCHAR(20);
BEGIN
    SELECT estado INTO v_estado FROM academico.matriculas WHERE id = p_matricula_id FOR UPDATE;
    IF v_estado IS NULL THEN
        RAISE EXCEPTION 'La matrícula con id % no existe.', p_matricula_id;
    END IF;
    IF v_estado = 'cancelada' THEN
        RAISE NOTICE 'La matrícula % ya se encontraba cancelada.', p_matricula_id;
        RETURN;
    END IF;
    UPDATE academico.matriculas SET estado = 'cancelada' WHERE id = p_matricula_id;
    RAISE NOTICE 'Matrícula % cancelada (estado anterior: %). Historial conservado.', p_matricula_id, v_estado;
END;
$$;
```

### 5.6 Asignar docente activo a un grupo abierto
```sql
CREATE OR REPLACE PROCEDURE academico.sp_asignar_docente_grupo(p_grupo_id INTEGER, p_docente_id INTEGER)
LANGUAGE plpgsql AS $$
DECLARE v_grupo_estado VARCHAR(20); v_docente_estado VARCHAR(20);
BEGIN
    SELECT estado INTO v_grupo_estado FROM academico.grupos WHERE id = p_grupo_id;
    IF v_grupo_estado IS NULL THEN RAISE EXCEPTION 'El grupo % no existe.', p_grupo_id; END IF;
    IF v_grupo_estado <> 'abierto' THEN
        RAISE EXCEPTION 'Solo se puede asignar docente a un grupo abierto (grupo % está en estado %).', p_grupo_id, v_grupo_estado;
    END IF;
    SELECT estado INTO v_docente_estado FROM academico.docentes WHERE id = p_docente_id;
    IF v_docente_estado IS NULL THEN RAISE EXCEPTION 'El docente % no existe.', p_docente_id; END IF;
    IF v_docente_estado <> 'activo' THEN
        RAISE EXCEPTION 'El docente % no está activo (estado: %).', p_docente_id, v_docente_estado;
    END IF;
    UPDATE academico.grupos SET docente_id = p_docente_id WHERE id = p_grupo_id;
    RAISE NOTICE 'Docente % asignado correctamente al grupo %.', p_docente_id, p_grupo_id;
END;
$$;
```

### 5.7 Modificar cupo de un grupo sin quedar por debajo de confirmadas
```sql
CREATE OR REPLACE PROCEDURE academico.sp_modificar_cupo_grupo(p_grupo_id INTEGER, p_nuevo_cupo INTEGER)
LANGUAGE plpgsql AS $$
DECLARE v_cupo_actual INTEGER; v_confirmadas INTEGER;
BEGIN
    IF p_nuevo_cupo IS NULL OR p_nuevo_cupo <= 0 THEN
        RAISE EXCEPTION 'El nuevo cupo debe ser un entero positivo (recibido: %).', p_nuevo_cupo;
    END IF;
    SELECT cupo INTO v_cupo_actual FROM academico.grupos WHERE id = p_grupo_id FOR UPDATE;
    IF v_cupo_actual IS NULL THEN RAISE EXCEPTION 'El grupo % no existe.', p_grupo_id; END IF;

    SELECT COUNT(*)::INTEGER INTO v_confirmadas
    FROM academico.matriculas WHERE grupo_id = p_grupo_id AND estado = 'confirmada';

    IF p_nuevo_cupo < v_confirmadas THEN
        RAISE EXCEPTION 'No se puede cambiar el cupo del grupo % a %: tiene % matrículas confirmadas.',
            p_grupo_id, p_nuevo_cupo, v_confirmadas;
    END IF;
    UPDATE academico.grupos SET cupo = p_nuevo_cupo WHERE id = p_grupo_id;
    RAISE NOTICE 'Cupo del grupo % actualizado de % a % (ocupación actual: %).',
        p_grupo_id, v_cupo_actual, p_nuevo_cupo, v_confirmadas;
END;
$$;
```

### 5.8 Asociar curso a programa evitando duplicados
```sql
CREATE OR REPLACE PROCEDURE academico.sp_asociar_curso_programa(p_programa_id INTEGER, p_curso_id INTEGER)
LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.programas WHERE id = p_programa_id) THEN
        RAISE EXCEPTION 'El programa % no existe.', p_programa_id USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM academico.cursos WHERE id = p_curso_id) THEN
        RAISE EXCEPTION 'El curso % no existe.', p_curso_id USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF EXISTS (SELECT 1 FROM academico.programa_cursos WHERE programa_id = p_programa_id AND curso_id = p_curso_id) THEN
        RAISE EXCEPTION 'El curso % ya está asociado al programa %.', p_curso_id, p_programa_id USING ERRCODE = 'unique_violation';
    END IF;
    INSERT INTO academico.programa_cursos (programa_id, curso_id) VALUES (p_programa_id, p_curso_id);
    RAISE NOTICE 'Curso % asociado correctamente al programa %.', p_curso_id, p_programa_id;
END;
$$;
```

### 5.9 Registrar actividad activa verificando que la suma no supere 100 %
```sql
CREATE OR REPLACE PROCEDURE academico.sp_registrar_actividad(
    p_grupo_id INTEGER, p_nombre VARCHAR(100), p_fecha DATE, p_peso NUMERIC(5, 2)
)
LANGUAGE plpgsql AS $$
DECLARE v_suma_actual NUMERIC(7, 2); v_nuevo_id INTEGER;
BEGIN
    IF p_peso IS NULL OR p_peso <= 0 OR p_peso > 100 THEN
        RAISE EXCEPTION 'El peso debe estar entre 0.01 y 100.00 (recibido: %).', p_peso;
    END IF;
    PERFORM 1 FROM academico.grupos WHERE id = p_grupo_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El grupo % no existe.', p_grupo_id USING ERRCODE = 'foreign_key_violation';
    END IF;
    SELECT COALESCE(SUM(peso), 0) INTO v_suma_actual
    FROM academico.actividades WHERE grupo_id = p_grupo_id AND estado = 'activa';

    IF (v_suma_actual + p_peso) > 100 THEN
        RAISE EXCEPTION 'La actividad excede el 100%% en el grupo % (actual: % %%, nuevo: % %%, total: % %%).',
            p_grupo_id, v_suma_actual, p_peso, (v_suma_actual + p_peso);
    END IF;
    INSERT INTO academico.actividades (grupo_id, nombre, fecha, peso, estado)
    VALUES (p_grupo_id, p_nombre, p_fecha, p_peso, 'activa') RETURNING id INTO v_nuevo_id;

    RAISE NOTICE 'Actividad % (%) registrada en grupo %. Peso acumulado: % %%.',
        v_nuevo_id, p_nombre, p_grupo_id, (v_suma_actual + p_peso);
END;
$$;
```

### 5.10 Registrar o actualizar calificación validando relaciones, estados y rango
```sql
CREATE OR REPLACE PROCEDURE academico.sp_registrar_calificacion(
    p_matricula_id INTEGER, p_actividad_id INTEGER, p_nota NUMERIC(4, 2)
)
LANGUAGE plpgsql AS $$
DECLARE v_mat_grupo INTEGER; v_mat_estado VARCHAR(20); v_act_grupo INTEGER; v_act_estado VARCHAR(20);
BEGIN
    IF p_nota IS NULL OR p_nota < 0 OR p_nota > 5 THEN
        RAISE EXCEPTION 'La nota debe estar entre 0.00 y 5.00 (recibida: %).', p_nota;
    END IF;
    SELECT grupo_id, estado INTO v_mat_grupo, v_mat_estado FROM academico.matriculas WHERE id = p_matricula_id;
    IF v_mat_grupo IS NULL THEN RAISE EXCEPTION 'La matrícula % no existe.', p_matricula_id USING ERRCODE = 'foreign_key_violation'; END IF;
    IF v_mat_estado <> 'confirmada' THEN RAISE EXCEPTION 'La matrícula % no está confirmada (estado: %).', p_matricula_id, v_mat_estado; END IF;

    SELECT grupo_id, estado INTO v_act_grupo, v_act_estado FROM academico.actividades WHERE id = p_actividad_id;
    IF v_act_grupo IS NULL THEN RAISE EXCEPTION 'La actividad % no existe.', p_actividad_id USING ERRCODE = 'foreign_key_violation'; END IF;
    IF v_act_estado <> 'activa' THEN RAISE EXCEPTION 'La actividad % no está activa (estado: %).', p_actividad_id, v_act_estado; END IF;
    IF v_mat_grupo <> v_act_grupo THEN
        RAISE EXCEPTION 'La actividad % (grupo %) no corresponde al grupo % de la matrícula %.',
            p_actividad_id, v_act_grupo, v_mat_grupo, p_matricula_id;
    END IF;

    INSERT INTO academico.calificaciones (matricula_id, actividad_id, nota, fecha_registro)
    VALUES (p_matricula_id, p_actividad_id, p_nota, CURRENT_TIMESTAMP)
    ON CONFLICT (matricula_id, actividad_id)
    DO UPDATE SET nota = EXCLUDED.nota, fecha_registro = CURRENT_TIMESTAMP;

    RAISE NOTICE 'Calificación registrada/actualizada: matrícula %, actividad %, nota %.', p_matricula_id, p_actividad_id, p_nota;
END;
$$;
```

### 5.11 Mostrar mediante `RAISE NOTICE` confirmadas y cupos disponibles de un grupo
```sql
CREATE OR REPLACE PROCEDURE academico.sp_mostrar_ocupacion_grupo(p_grupo_id INTEGER)
LANGUAGE plpgsql AS $$
DECLARE v_codigo VARCHAR(20); v_cupo INTEGER; v_confirmadas INTEGER; v_disponibles INTEGER;
BEGIN
    SELECT codigo, cupo INTO v_codigo, v_cupo FROM academico.grupos WHERE id = p_grupo_id;
    IF v_codigo IS NULL THEN RAISE EXCEPTION 'El grupo % no existe.', p_grupo_id; END IF;
    SELECT COUNT(*)::INTEGER INTO v_confirmadas FROM academico.matriculas WHERE grupo_id = p_grupo_id AND estado = 'confirmada';
    v_disponibles := academico.fn_cupos_disponibles_grupo(p_grupo_id);
    RAISE NOTICE 'Grupo % (id %): cupo total = %, matrículas confirmadas = %, cupos disponibles = %.',
        v_codigo, p_grupo_id, v_cupo, v_confirmadas, v_disponibles;
END;
$$;
```

### 5.12 Calcular y mostrar la nota final de una matrícula o informar si está incompleta
```sql
CREATE OR REPLACE PROCEDURE academico.sp_mostrar_nota_final_matricula(p_matricula_id INTEGER)
LANGUAGE plpgsql AS $$
DECLARE v_estado VARCHAR(20); v_nota NUMERIC(4, 2); v_clasif VARCHAR(30);
BEGIN
    SELECT estado INTO v_estado FROM academico.matriculas WHERE id = p_matricula_id;
    IF v_estado IS NULL THEN RAISE EXCEPTION 'La matrícula % no existe.', p_matricula_id; END IF;
    v_nota   := academico.fn_nota_final_matricula(p_matricula_id);
    v_clasif := academico.fn_clasificar_nota_final(v_nota);
    IF v_nota IS NULL THEN
        RAISE NOTICE 'Matrícula % (estado: %): sin información completa (pesos incompletos o calificaciones faltantes).', p_matricula_id, v_estado;
    ELSE
        RAISE NOTICE 'Matrícula %: nota final = % (%).', p_matricula_id, v_nota, v_clasif;
    END IF;
END;
$$;
```

### 5.13 Cerrar un grupo si sus pesos suman 100 % y todas las confirmadas tienen nota completa
```sql
CREATE OR REPLACE PROCEDURE academico.sp_cerrar_grupo(p_grupo_id INTEGER)
LANGUAGE plpgsql AS $$
DECLARE v_estado VARCHAR(20); v_suma_pesos NUMERIC(7, 2); v_incompletas INTEGER;
BEGIN
    SELECT estado INTO v_estado FROM academico.grupos WHERE id = p_grupo_id FOR UPDATE;
    IF v_estado IS NULL THEN RAISE EXCEPTION 'El grupo % no existe.', p_grupo_id; END IF;
    IF v_estado <> 'abierto' THEN
        RAISE EXCEPTION 'Solo se puede cerrar un grupo abierto (grupo % está en estado %).', p_grupo_id, v_estado;
    END IF;
    SELECT COALESCE(SUM(peso), 0) INTO v_suma_pesos
    FROM academico.actividades WHERE grupo_id = p_grupo_id AND estado = 'activa';

    IF v_suma_pesos <> 100 THEN
        RAISE EXCEPTION 'No se puede cerrar el grupo %: las actividades activas suman % %% (se requiere exactamente 100%%).',
            p_grupo_id, v_suma_pesos;
    END IF;
    SELECT COUNT(*)::INTEGER INTO v_incompletas
    FROM academico.matriculas m
    WHERE m.grupo_id = p_grupo_id AND m.estado = 'confirmada'
      AND academico.fn_nota_final_matricula(m.id) IS NULL;

    IF v_incompletas > 0 THEN
        RAISE EXCEPTION 'No se puede cerrar el grupo %: existen % matrículas confirmadas sin nota final completa.',
            p_grupo_id, v_incompletas;
    END IF;
    UPDATE academico.grupos SET estado = 'cerrado' WHERE id = p_grupo_id;
    RAISE NOTICE 'Grupo % cerrado exitosamente.', p_grupo_id;
END;
$$;
```

### 5.14 Actualizar en una sola operación datos de contacto de un estudiante y auditar
```sql
CREATE OR REPLACE PROCEDURE academico.sp_actualizar_contacto_estudiante(
    p_estudiante_id INTEGER, p_nuevo_correo VARCHAR(120), p_nuevo_telefono VARCHAR(30)
)
LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM academico.estudiantes WHERE id = p_estudiante_id) THEN
        RAISE EXCEPTION 'El estudiante % no existe.', p_estudiante_id;
    END IF;
    -- Operación atómica única; trg_01_auditoria_estudiantes registra valor_anterior y valor_nuevo
    UPDATE academico.estudiantes
    SET correo = p_nuevo_correo, telefono = p_nuevo_telefono
    WHERE id = p_estudiante_id;

    RAISE NOTICE 'Datos de contacto del estudiante % actualizados y auditados.', p_estudiante_id;
END;
$$;
```

### 5.15 Manejo de excepciones por duplicidad y clave foránea sin ocultar errores inesperados
```sql
CREATE OR REPLACE PROCEDURE academico.sp_registrar_matricula_con_excepciones(
    p_estudiante_id INTEGER, p_grupo_id INTEGER, p_estado VARCHAR(20) DEFAULT 'pendiente'
)
LANGUAGE plpgsql AS $$
DECLARE v_mat_id INTEGER;
BEGIN
    INSERT INTO academico.matriculas (estudiante_id, grupo_id, estado)
    VALUES (p_estudiante_id, p_grupo_id, p_estado)
    RETURNING id INTO v_mat_id;
    RAISE NOTICE 'Matrícula % registrada en estado %.', v_mat_id, p_estado;
EXCEPTION
    WHEN unique_violation THEN
        RAISE EXCEPTION 'Duplicidad detectada (SQLSTATE 23505): el estudiante % ya tiene una matrícula en el grupo %.',
            p_estudiante_id, p_grupo_id USING ERRCODE = 'unique_violation';
    WHEN foreign_key_violation THEN
        RAISE EXCEPTION 'Referencia inválida (SQLSTATE 23503): verifique que el estudiante % y el grupo % existan.',
            p_estudiante_id, p_grupo_id USING ERRCODE = 'foreign_key_violation';
    WHEN OTHERS THEN
        RAISE NOTICE 'Error inesperado al registrar matrícula (SQLSTATE %): %', SQLSTATE, SQLERRM;
        RAISE;
END;
$$;
```

---

## Bloque 6: Funciones Almacenadas (8 ejercicios)

### 6.1 Número de estudiantes activos de un programa (Escalar)
```sql
CREATE OR REPLACE FUNCTION academico.fn_estudiantes_activos_programa(p_programa_id INTEGER)
RETURNS INTEGER LANGUAGE plpgsql STABLE AS $$
DECLARE v_total INTEGER;
BEGIN
    SELECT COUNT(*)::INTEGER INTO v_total
    FROM academico.estudiantes WHERE programa_id = p_programa_id AND estado = 'activo';
    RETURN COALESCE(v_total, 0);
END;
$$;
```

### 6.2 Cupos disponibles de un grupo (Escalar)
```sql
CREATE OR REPLACE FUNCTION academico.fn_cupos_disponibles_grupo(p_grupo_id INTEGER)
RETURNS INTEGER LANGUAGE plpgsql STABLE AS $$
DECLARE v_cupo INTEGER; v_confirmadas INTEGER;
BEGIN
    SELECT cupo INTO v_cupo FROM academico.grupos WHERE id = p_grupo_id;
    IF v_cupo IS NULL THEN RETURN NULL; END IF;
    SELECT COUNT(*)::INTEGER INTO v_confirmadas
    FROM academico.matriculas WHERE grupo_id = p_grupo_id AND estado = 'confirmada';
    RETURN v_cupo - v_confirmadas;
END;
$$;
```

### 6.3 Indicar si un estudiante tiene matrícula confirmada en un grupo (Escalar Booleana)
```sql
CREATE OR REPLACE FUNCTION academico.fn_tiene_matricula_confirmada(p_estudiante_id INTEGER, p_grupo_id INTEGER)
RETURNS BOOLEAN LANGUAGE plpgsql STABLE AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM academico.matriculas
        WHERE estudiante_id = p_estudiante_id AND grupo_id = p_grupo_id AND estado = 'confirmada'
    );
END;
$$;
```

### 6.4 Nombre completo de un docente (Escalar)
```sql
CREATE OR REPLACE FUNCTION academico.fn_nombre_completo_docente(p_docente_id INTEGER)
RETURNS TEXT LANGUAGE plpgsql STABLE AS $$
DECLARE v_nombre_completo TEXT;
BEGIN
    IF p_docente_id IS NULL THEN RETURN NULL; END IF;
    SELECT TRIM(nombres || ' ' || apellidos) INTO v_nombre_completo
    FROM academico.docentes WHERE id = p_docente_id;
    RETURN v_nombre_completo;
END;
$$;
```

### 6.5 Nota final ponderada de una matrícula según las reglas (Escalar)
```sql
CREATE OR REPLACE FUNCTION academico.fn_nota_final_matricula(p_matricula_id INTEGER)
RETURNS NUMERIC(4, 2) LANGUAGE plpgsql STABLE AS $$
DECLARE
    v_grupo_id INTEGER; v_estado_mat VARCHAR(20);
    v_num_act INTEGER; v_suma_pesos NUMERIC(7, 2);
    v_num_calif INTEGER; v_nota_final NUMERIC(4, 2);
BEGIN
    SELECT grupo_id, estado INTO v_grupo_id, v_estado_mat
    FROM academico.matriculas WHERE id = p_matricula_id;
    IF v_grupo_id IS NULL OR v_estado_mat <> 'confirmada' THEN RETURN NULL; END IF;

    SELECT COUNT(*)::INTEGER, COALESCE(SUM(peso), 0) INTO v_num_act, v_suma_pesos
    FROM academico.actividades WHERE grupo_id = v_grupo_id AND estado = 'activa';
    IF v_num_act = 0 OR v_suma_pesos <> 100 THEN RETURN NULL; END IF;

    SELECT COUNT(*)::INTEGER, ROUND(SUM(c.nota * a.peso / 100.0), 2)
    INTO v_num_calif, v_nota_final
    FROM academico.calificaciones c
    JOIN academico.actividades a ON a.id = c.actividad_id
    WHERE c.matricula_id = p_matricula_id AND a.grupo_id = v_grupo_id AND a.estado = 'activa';

    IF v_num_calif <> v_num_act THEN RETURN NULL; END IF;
    RETURN v_nota_final;
END;
$$;
```

### 6.6 Grupos de un período con curso, docente y ocupación (Tabular)
```sql
CREATE OR REPLACE FUNCTION academico.fn_grupos_periodo_ocupacion(p_periodo_id INTEGER)
RETURNS TABLE (
    grupo_id INTEGER, codigo_grupo VARCHAR(20), curso_codigo VARCHAR(20),
    curso_nombre VARCHAR(120), docente_nombre TEXT, cupo INTEGER,
    matriculas_confirmadas BIGINT, cupos_disponibles INTEGER,
    porcentaje_ocupacion NUMERIC(5, 2), estado VARCHAR(20)
)
LANGUAGE plpgsql STABLE AS $$
BEGIN
    RETURN QUERY
    SELECT g.id, g.codigo, c.codigo, c.nombre,
           academico.fn_nombre_completo_docente(g.docente_id), g.cupo,
           COUNT(m.id), (g.cupo - COUNT(m.id))::INTEGER,
           ROUND((COUNT(m.id)::NUMERIC / g.cupo) * 100, 2), g.estado
    FROM academico.grupos g
    JOIN academico.cursos c ON c.id = g.curso_id
    LEFT JOIN academico.matriculas m ON m.grupo_id = g.id AND m.estado = 'confirmada'
    WHERE g.periodo_id = p_periodo_id
    GROUP BY g.id, g.codigo, c.codigo, c.nombre, g.docente_id, g.cupo, g.estado
    ORDER BY c.codigo, g.codigo;
END;
$$;
```

### 6.7 Estudiantes con matrícula confirmada en un grupo y su nota final (Tabular)
```sql
CREATE OR REPLACE FUNCTION academico.fn_estudiantes_notas_grupo(p_grupo_id INTEGER)
RETURNS TABLE (
    matricula_id INTEGER, estudiante_id INTEGER, documento VARCHAR(30),
    nombre_completo TEXT, nota_final NUMERIC(4, 2)
)
LANGUAGE plpgsql STABLE AS $$
BEGIN
    RETURN QUERY
    SELECT m.id, e.id, e.documento, TRIM(e.nombres || ' ' || e.apellidos),
           academico.fn_nota_final_matricula(m.id)
    FROM academico.matriculas m
    JOIN academico.estudiantes e ON e.id = m.estudiante_id
    WHERE m.grupo_id = p_grupo_id AND m.estado = 'confirmada'
    ORDER BY e.apellidos, e.nombres;
END;
$$;
```

### 6.8 Clasificar una nota final (Escalar)
```sql
CREATE OR REPLACE FUNCTION academico.fn_clasificar_nota_final(p_nota NUMERIC)
RETURNS VARCHAR(30) LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
    IF p_nota IS NULL THEN RETURN 'sin información completa';
    ELSIF p_nota >= 3.0 THEN RETURN 'aprobada';
    ELSE RETURN 'reprobada';
    END IF;
END;
$$;
```

---

## Bloque 7: Triggers (15 ejercicios)

### 7.1 Auditoría de actualizaciones en datos principales de estudiantes
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_auditoria_estudiantes()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF (OLD.documento, OLD.nombres, OLD.apellidos, OLD.correo, OLD.telefono, OLD.estado, OLD.programa_id)
       IS DISTINCT FROM
       (NEW.documento, NEW.nombres, NEW.apellidos, NEW.correo, NEW.telefono, NEW.estado, NEW.programa_id) THEN
        INSERT INTO academico.auditoria (tabla, operacion, registro_id, valor_anterior, valor_nuevo, usuario, fecha)
        VALUES (
            'estudiantes', TG_OP, NEW.id,
            jsonb_build_object('documento', OLD.documento, 'nombres', OLD.nombres, 'apellidos', OLD.apellidos,
                               'correo', OLD.correo, 'telefono', OLD.telefono, 'estado', OLD.estado, 'programa_id', OLD.programa_id),
            jsonb_build_object('documento', NEW.documento, 'nombres', NEW.nombres, 'apellidos', NEW.apellidos,
                               'correo', NEW.correo, 'telefono', NEW.telefono, 'estado', NEW.estado, 'programa_id', NEW.programa_id),
            CURRENT_USER, CURRENT_TIMESTAMP
        );
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_01_auditoria_estudiantes
AFTER UPDATE ON academico.estudiantes FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_auditoria_estudiantes();
```

### 7.2 Auditoría al cambiar el estado de una matrícula
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_auditoria_estado_matricula()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.estado IS DISTINCT FROM NEW.estado THEN
        INSERT INTO academico.auditoria (tabla, operacion, registro_id, valor_anterior, valor_nuevo, usuario, fecha)
        VALUES (
            'matriculas', TG_OP, NEW.id,
            jsonb_build_object('estado', OLD.estado, 'grupo_id', OLD.grupo_id, 'estudiante_id', OLD.estudiante_id),
            jsonb_build_object('estado', NEW.estado, 'grupo_id', NEW.grupo_id, 'estudiante_id', NEW.estudiante_id),
            CURRENT_USER, CURRENT_TIMESTAMP
        );
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_02_auditoria_estado_matricula
AFTER UPDATE OF estado ON academico.matriculas FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_auditoria_estado_matricula();
```

### 7.3 Impedir confirmar matrícula de un estudiante inactivo
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_estudiante_activo()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_estado_estudiante VARCHAR(20);
BEGIN
    IF NEW.estado = 'confirmada' THEN
        SELECT estado INTO v_estado_estudiante FROM academico.estudiantes WHERE id = NEW.estudiante_id;
        IF v_estado_estudiante IS NULL THEN
            RAISE EXCEPTION 'El estudiante con id % no existe.', NEW.estudiante_id USING ERRCODE = 'foreign_key_violation';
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
BEFORE INSERT OR UPDATE ON academico.matriculas FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_estudiante_activo();
```

### 7.4 Impedir confirmar matrícula en grupo o período no abierto
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_grupo_periodo_abierto()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_estado_grupo VARCHAR(20); v_estado_periodo VARCHAR(20);
BEGIN
    IF NEW.estado = 'confirmada' THEN
        SELECT g.estado, p.estado INTO v_estado_grupo, v_estado_periodo
        FROM academico.grupos g JOIN academico.periodos p ON p.id = g.periodo_id
        WHERE g.id = NEW.grupo_id;
        IF v_estado_grupo IS NULL THEN
            RAISE EXCEPTION 'El grupo con id % no existe.', NEW.grupo_id USING ERRCODE = 'foreign_key_violation';
        END IF;
        IF v_estado_grupo <> 'abierto' THEN
            RAISE EXCEPTION 'No se puede confirmar la matrícula: el grupo % no está abierto (estado: %).', NEW.grupo_id, v_estado_grupo;
        END IF;
        IF v_estado_periodo <> 'abierto' THEN
            RAISE EXCEPTION 'No se puede confirmar la matrícula: el período del grupo % no está abierto (estado: %).', NEW.grupo_id, v_estado_periodo;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_04_validar_grupo_periodo_abierto
BEFORE INSERT OR UPDATE ON academico.matriculas FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_grupo_periodo_abierto();
```

### 7.5 Validar que el curso pertenezca al programa actual del estudiante
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_curso_programa_estudiante()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_programa_id INTEGER; v_curso_id INTEGER; v_pertenece BOOLEAN;
BEGIN
    IF NEW.estado = 'confirmada' THEN
        SELECT programa_id INTO v_programa_id FROM academico.estudiantes WHERE id = NEW.estudiante_id;
        SELECT curso_id INTO v_curso_id FROM academico.grupos WHERE id = NEW.grupo_id;
        SELECT EXISTS (
            SELECT 1 FROM academico.programa_cursos WHERE programa_id = v_programa_id AND curso_id = v_curso_id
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
BEFORE INSERT OR UPDATE ON academico.matriculas FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_curso_programa_estudiante();
```

### 7.6 Impedir superar el cupo por matrículas confirmadas (control concurrente `FOR UPDATE`)
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_cupo_matricula()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_cupo INTEGER; v_confirmadas INTEGER;
BEGIN
    IF NEW.estado = 'confirmada' THEN
        -- Bloquea la fila padre en grupos para serializar confirmaciones concurrentes
        SELECT cupo INTO v_cupo FROM academico.grupos WHERE id = NEW.grupo_id FOR UPDATE;
        IF v_cupo IS NULL THEN
            RAISE EXCEPTION 'El grupo con id % no existe.', NEW.grupo_id USING ERRCODE = 'foreign_key_violation';
        END IF;
        SELECT COUNT(*) INTO v_confirmadas
        FROM academico.matriculas
        WHERE grupo_id = NEW.grupo_id AND estado = 'confirmada' AND id IS DISTINCT FROM NEW.id;
        IF (v_confirmadas + 1) > v_cupo THEN
            RAISE EXCEPTION 'Cupo agotado para el grupo %: cupo máximo %, confirmadas actuales %.',
                NEW.grupo_id, v_cupo, v_confirmadas;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_06_validar_cupo_matricula
BEFORE INSERT OR UPDATE ON academico.matriculas FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_cupo_matricula();
```

### 7.7 Impedir reducir el cupo por debajo de la ocupación confirmada (coordinado con 7.6)
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_reduccion_cupo()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_confirmadas INTEGER;
BEGIN
    IF NEW.cupo < 1 THEN
        RAISE EXCEPTION 'El cupo del grupo % debe ser un entero positivo.', NEW.id;
    END IF;
    IF NEW.cupo < OLD.cupo THEN
        SELECT COUNT(*) INTO v_confirmadas
        FROM academico.matriculas WHERE grupo_id = NEW.id AND estado = 'confirmada';
        IF NEW.cupo < v_confirmadas THEN
            RAISE EXCEPTION 'No se puede reducir el cupo del grupo % a %: existen % matrículas confirmadas.',
                NEW.id, NEW.cupo, v_confirmadas;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_07_validar_reduccion_cupo
BEFORE UPDATE OF cupo ON academico.grupos FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_reduccion_cupo();
```

### 7.8 Impedir asignar un docente inactivo a un grupo
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_docente_activo()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_estado_docente VARCHAR(20);
BEGIN
    IF NEW.docente_id IS NOT NULL THEN
        SELECT estado INTO v_estado_docente FROM academico.docentes WHERE id = NEW.docente_id;
        IF v_estado_docente IS NULL THEN
            RAISE EXCEPTION 'El docente con id % no existe.', NEW.docente_id USING ERRCODE = 'foreign_key_violation';
        END IF;
        IF v_estado_docente <> 'activo' THEN
            RAISE EXCEPTION 'No se puede asignar el docente % al grupo: su estado es %.', NEW.docente_id, v_estado_docente;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_08_validar_docente_activo
BEFORE INSERT OR UPDATE OF docente_id ON academico.grupos FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_docente_activo();
```

### 7.9 Impedir eliminar estudiante con matrículas asociadas (complementa `FK RESTRICT`)
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_impedir_borrar_estudiante()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.matriculas WHERE estudiante_id = OLD.id) THEN
        RAISE EXCEPTION 'No se puede eliminar el estudiante %: tiene matrículas asociadas.', OLD.id;
    END IF;
    RETURN OLD;
END;
$$;

CREATE OR REPLACE TRIGGER trg_09_impedir_borrar_estudiante
BEFORE DELETE ON academico.estudiantes FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_impedir_borrar_estudiante();
```

### 7.10 Impedir eliminar curso con grupos asociados (complementa `FK RESTRICT`)
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_impedir_borrar_curso()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM academico.grupos WHERE curso_id = OLD.id) THEN
        RAISE EXCEPTION 'No se puede eliminar el curso %: tiene grupos asociados.', OLD.id;
    END IF;
    RETURN OLD;
END;
$$;

CREATE OR REPLACE TRIGGER trg_10_impedir_borrar_curso
BEFORE DELETE ON academico.cursos FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_impedir_borrar_curso();
```

### 7.11 Validar rango de nota $[0, 5]$ (complementa restricción `CHECK`)
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_rango_nota()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.nota IS NULL OR NEW.nota < 0 OR NEW.nota > 5 THEN
        RAISE EXCEPTION 'La nota (%) debe estar comprendida entre 0.00 y 5.00.', NEW.nota;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_11_validar_rango_nota
BEFORE INSERT OR UPDATE OF nota ON academico.calificaciones FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_rango_nota();
```

### 7.12 Impedir calificar actividad de otro grupo, matrícula no confirmada o actividad inactiva
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_calificacion_grupo()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_mat_grupo_id INTEGER; v_mat_estado VARCHAR(20); v_act_grupo_id INTEGER; v_act_estado VARCHAR(20);
BEGIN
    SELECT grupo_id, estado INTO v_mat_grupo_id, v_mat_estado FROM academico.matriculas WHERE id = NEW.matricula_id;
    SELECT grupo_id, estado INTO v_act_grupo_id, v_act_estado FROM academico.actividades WHERE id = NEW.actividad_id;
    IF v_mat_grupo_id IS NULL THEN RAISE EXCEPTION 'La matrícula % no existe.', NEW.matricula_id USING ERRCODE = 'foreign_key_violation'; END IF;
    IF v_act_grupo_id IS NULL THEN RAISE EXCEPTION 'La actividad % no existe.', NEW.actividad_id USING ERRCODE = 'foreign_key_violation'; END IF;
    IF v_mat_grupo_id <> v_act_grupo_id THEN
        RAISE EXCEPTION 'La actividad % (grupo %) no pertenece al mismo grupo (%) de la matrícula %.',
            NEW.actividad_id, v_act_grupo_id, v_mat_grupo_id, NEW.matricula_id;
    END IF;
    IF v_mat_estado <> 'confirmada' THEN
        RAISE EXCEPTION 'Solo se pueden calificar matrículas confirmadas (matrícula % está en estado %).', NEW.matricula_id, v_mat_estado;
    END IF;
    IF v_act_estado <> 'activa' THEN
        RAISE EXCEPTION 'Solo se pueden calificar actividades activas (actividad % está en estado %).', NEW.actividad_id, v_act_estado;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_12_validar_calificacion_grupo
BEFORE INSERT OR UPDATE ON academico.calificaciones FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_calificacion_grupo();
```

### 7.13 Auditoría de calificación modificada
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_auditoria_calificaciones()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.nota IS DISTINCT FROM NEW.nota THEN
        INSERT INTO academico.auditoria (tabla, operacion, registro_id, valor_anterior, valor_nuevo, usuario, fecha)
        VALUES (
            'calificaciones', TG_OP, NEW.id,
            jsonb_build_object('matricula_id', OLD.matricula_id, 'actividad_id', OLD.actividad_id, 'nota', OLD.nota),
            jsonb_build_object('matricula_id', NEW.matricula_id, 'actividad_id', NEW.actividad_id, 'nota', NEW.nota),
            CURRENT_USER, CURRENT_TIMESTAMP
        );
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_13_auditoria_calificaciones
AFTER UPDATE OF nota ON academico.calificaciones FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_auditoria_calificaciones();
```

### 7.14 Impedir superar el 100 % de pesos activos por grupo (concurrencia `FOR UPDATE`)
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_validar_peso_actividades()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE v_suma_otros NUMERIC(7, 2);
BEGIN
    IF NEW.estado = 'activa' THEN
        -- Serializa inserciones/actualizaciones concurrentes de actividades en el mismo grupo
        PERFORM 1 FROM academico.grupos WHERE id = NEW.grupo_id FOR UPDATE;
        SELECT COALESCE(SUM(peso), 0) INTO v_suma_otros
        FROM academico.actividades
        WHERE grupo_id = NEW.grupo_id AND estado = 'activa' AND id IS DISTINCT FROM NEW.id;
        IF (v_suma_otros + NEW.peso) > 100 THEN
            RAISE EXCEPTION 'La suma de pesos activos del grupo % superaría 100 (actual: %, nuevo peso: %, total: %).',
                NEW.grupo_id, v_suma_otros, NEW.peso, (v_suma_otros + NEW.peso);
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_14_validar_peso_actividades
BEFORE INSERT OR UPDATE ON academico.actividades FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_validar_peso_actividades();
```

### 7.15 Auditoría al cerrar o cancelar un grupo
```sql
CREATE OR REPLACE FUNCTION academico.fn_trg_auditoria_cierre_cancelacion_grupo()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.estado IS DISTINCT FROM NEW.estado AND NEW.estado IN ('cerrado', 'cancelado') THEN
        INSERT INTO academico.auditoria (tabla, operacion, registro_id, valor_anterior, valor_nuevo, usuario, fecha)
        VALUES (
            'grupos', TG_OP, NEW.id,
            jsonb_build_object('codigo', OLD.codigo, 'estado', OLD.estado),
            jsonb_build_object('codigo', NEW.codigo, 'estado', NEW.estado),
            CURRENT_USER, CURRENT_TIMESTAMP
        );
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_15_auditoria_cierre_cancelacion_grupo
AFTER UPDATE OF estado ON academico.grupos FOR EACH ROW
EXECUTE FUNCTION academico.fn_trg_auditoria_cierre_cancelacion_grupo();
```