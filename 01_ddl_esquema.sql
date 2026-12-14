-- ============================================================================
-- 01_ddl_esquema.sql
-- Proyecto: Gestión Académica en PostgreSQL
-- ============================================================================

ALTER DATABASE gestion_academica SET timezone TO 'America/Bogota';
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