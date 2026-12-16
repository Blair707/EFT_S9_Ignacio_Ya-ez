-- PRY2205 CONSULTA DE BASES DE DATOS - EVALUACIÓN FINAL TRANSVERSAL

-- ORDEN DE EJECUCIÓN
--   1. SYSTEM | Caso 1: usuarios, roles y privilegios
--   2. PRY2205_EFT | Script que crea y puebla las tablas (archivo aparte)
--   3. PRY2205_EFT | Caso 1: sinónimos y permisos sobre las tablas
--   4. PRY2205_EFT_DES | Caso 2: informe de cobro mensual
--   5. PRY2205_EFT_CON | Caso 2: consulta del informe
--   6. PRY2205_EFT | Caso 3.1: vista  /  Caso 3.2: índices
--   7. PRY2205_EFT_CON | Caso 3.1: consulta de la vista


-- 1. USUARIO SYSTEM

-- CASO 1: ESTRATEGIA DE SEGURIDAD

-- Los usuarios se crean en la base conectable XEPDB1 (XE 18c / 21c).
-- (En XE 11g esta línea no aplica y se omite)

ALTER SESSION SET CONTAINER = XEPDB1;

SHOW USER

-- Limpieza: Para ejecutar todo nuevamente desde cero
-- DROP PUBLIC SYNONYM SYN_CLIENTE;
-- DROP PUBLIC SYNONYM SYN_TARJETA;
-- DROP PUBLIC SYNONYM SYN_CUOTA;
-- DROP PUBLIC SYNONYM SYN_PAGO_MENSUAL;
-- DROP PUBLIC SYNONYM SYN_COBRO_MENSUAL;
-- DROP PUBLIC SYNONYM SYN_INFO_CLIENTE;
-- DROP USER PRY2205_EFT_CON CASCADE;
-- DROP USER PRY2205_EFT_DES CASCADE;
-- DROP USER PRY2205_EFT CASCADE;
-- DROP ROLE PRY2205_ROL_D;
-- DROP ROLE PRY2205_ROL_C;

CREATE USER PRY2205_EFT
IDENTIFIED BY "PangoCard_Own24"
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON USERS;

CREATE USER PRY2205_EFT_DES
IDENTIFIED BY "PangoCard_Dev24"
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON USERS;

CREATE USER PRY2205_EFT_CON
IDENTIFIED BY "PangoCard_Inf24"
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON USERS;

-- Creación de roles
CREATE ROLE PRY2205_ROL_D;
CREATE ROLE PRY2205_ROL_C;

-- Asignación de privilegios individuales
-- Son individuales porque cada usuario cumple una tarea distinta.

-- PRY2205_EFT: dueño de los objetos.
-- CREATE TABLE le permite también crear índices sobre sus propias tablas.
GRANT CREATE SESSION,
      CREATE TABLE,
      CREATE VIEW,
      CREATE SEQUENCE,
      CREATE SYNONYM,
      CREATE PUBLIC SYNONYM
TO PRY2205_EFT;

-- PRY2205_EFT_DES: desarrollador
GRANT CREATE SESSION,
      CREATE TABLE,
      CREATE SEQUENCE,
      CREATE TRIGGER
TO PRY2205_EFT_DES;

-- PRY2205_EFT_CON: solo se conecta y consulta
GRANT CREATE SESSION TO PRY2205_EFT_CON;

-- Asignación de roles
-- Los roles agrupan los permisos de consulta sobre los objetos
GRANT PRY2205_ROL_D TO PRY2205_EFT_DES;
GRANT PRY2205_ROL_C TO PRY2205_EFT_CON;

-- Comprobación
SELECT username, default_tablespace, temporary_tablespace
FROM dba_users
WHERE username LIKE 'PRY2205_EFT%'
ORDER BY username;

SELECT grantee, privilege
FROM dba_sys_privs
WHERE grantee LIKE 'PRY2205_EFT%'
ORDER BY grantee, privilege;

SELECT grantee, granted_role
FROM dba_role_privs
WHERE grantee LIKE 'PRY2205_EFT%'
ORDER BY grantee;

-- 2. USUARIO PRY2205_EFT

-- Ejecutar completo (F5) el script entregado:
-- PRY2205_EFT_S9_CreaEsquemaPoblado.sql
-- En la primera ejecución los DROP muestran error porque los objetos
-- todavía no existen; es normal.
-- Si se vuelve a ejecutar después, se pierden los permisos e índices
-- creados sobre las tablas y hay que crearlos otra vez.


-- 3. USUARIO PRY2205_EFT

SHOW USER

-- CASO 1: ESTRATEGIA DE NOMBRES ALTERNATIVOS

-- Sinónimos públicos: tablas que también usan otros usuarios.
-- El sinónimo oculta el dueño y el nombre real, pero no da acceso,
-- el acceso se controla con GRANT.

CREATE PUBLIC SYNONYM SYN_CLIENTE       FOR PRY2205_EFT.CLIENTE;
CREATE PUBLIC SYNONYM SYN_TARJETA       FOR PRY2205_EFT.TARJETA_CLIENTE;
CREATE PUBLIC SYNONYM SYN_CUOTA         FOR PRY2205_EFT.CUOTA_TRANSAC_TARJETA_CLIENTE;
CREATE PUBLIC SYNONYM SYN_PAGO_MENSUAL  FOR PRY2205_EFT.PAGO_MENSUAL_TARJETA_CLIENTE;
CREATE PUBLIC SYNONYM SYN_COBRO_MENSUAL FOR PRY2205_EFT.COBRO_MENSUAL_TARJETA;

-- Sinónimos privados: tablas que solo usa PRY2205_EFT en la vista del Caso 3
CREATE OR REPLACE SYNONYM PRIV_TIPO_CLIENTE FOR TIPO_CLIENTE;
CREATE OR REPLACE SYNONYM PRIV_PROFESION    FOR PROFESION_OFICIO;
CREATE OR REPLACE SYNONYM PRIV_COMUNA       FOR COMUNA;
CREATE OR REPLACE SYNONYM PRIV_REGION       FOR REGION;

-- Permisos de consulta mediante el rol: solo las 4 tablas del Caso 2
GRANT SELECT ON SYN_CLIENTE      TO PRY2205_ROL_D;
GRANT SELECT ON SYN_TARJETA      TO PRY2205_ROL_D;
GRANT SELECT ON SYN_CUOTA        TO PRY2205_ROL_D;
GRANT SELECT ON SYN_PAGO_MENSUAL TO PRY2205_ROL_D;

-- Permisos individuales sobre la tabla del informe.
-- INSERT y DELETE: cargar el informe y volver a procesar un periodo.
-- SELECT ... WITH GRANT OPTION: el desarrollador debe poder autorizar a
-- PRY2205_EFT_CON. Oracle no permite WITH GRANT OPTION en un rol.
GRANT INSERT, DELETE ON SYN_COBRO_MENSUAL TO PRY2205_EFT_DES;
GRANT SELECT ON SYN_COBRO_MENSUAL TO PRY2205_EFT_DES WITH GRANT OPTION;

-- Comprobación
SELECT synonym_name, table_name, owner AS tipo_o_dueno
FROM all_synonyms
WHERE table_owner = 'PRY2205_EFT'
ORDER BY owner, synonym_name;

SELECT grantee, table_name, privilege, grantable
FROM user_tab_privs_made
ORDER BY grantee, table_name;

-- 4. USUARIO PRY2205_EFT_DES

SHOW USER

-- CASO 2: INFORME DE COBRO MENSUAL

-- El periodo no se escribe como fecha fija: se calcula desde SYSDATE.
-- Desde diciembre de 2026 se retroceden 33 meses para simular MARZO 2024.
-- Si se ejecuta en otro mes, cambiar los cuatro -33 de esta sección
-- (enero de 2027 = 34).

SELECT TO_CHAR(ADD_MONTHS(SYSDATE, -33), 'YYYYMM') AS periodo_proceso
FROM dual;

-- Elimina el periodo si ya fue procesado, para poder ejecutarlo otra vez
DELETE FROM SYN_COBRO_MENSUAL
WHERE fecha_proceso = TO_NUMBER(TO_CHAR(ADD_MONTHS(SYSDATE, -33), 'YYYYMM'));

INSERT INTO SYN_COBRO_MENSUAL
      (fecha_proceso, nro_tarjeta, run_cliente, nombre_cliente,
       cupo_total_asignado, cupo_disponible_antes_pago, valor_pago_mes,
       saldo_pago_mes_ant, valor_total_pagar_mes, cupo_disponible_dp_pago,
       fecha_ultimo_pago)
SELECT cuo.periodo                                             AS FECHA_PROCESO,
       tar.nro_tarjeta                                         AS NRO_TARJETA,
       cli.numrun || '-' || cli.dvrun                          AS RUN_CLIENTE,
       SUBSTR(UPPER(TRIM(cli.pnombre) || ' ' || TRIM(cli.appaterno)), 1, 50)
                                                               AS NOMBRE_CLIENTE,
       tar.cupo_compra + tar.cupo_super_avance                 AS CUPO_TOTAL_ASIGNADO,
       tar.cupo_disp_compra + tar.cupo_disp_sp_avance          AS CUPO_DISPONIBLE_ANTES_PAGO,
       cuo.valor_cuotas                                        AS VALOR_PAGO_MES,
       NVL(pag.saldo_pendiente, 0)                             AS SALDO_PAGO_MES_ANT,
       cuo.valor_cuotas + NVL(pag.saldo_pendiente, 0)          AS VALOR_TOTAL_PAGAR_MES,
       tar.cupo_disp_compra + tar.cupo_disp_sp_avance
                            + cuo.valor_cuotas                 AS CUPO_DISPONIBLE_DP_PAGO,
       pag.fecha_ultimo_pago                                   AS FECHA_ULTIMO_PAGO
FROM SYN_CLIENTE cli
JOIN SYN_TARJETA tar
  ON tar.numrun = cli.numrun
-- Cuotas de cada tarjeta que vencen en el mes de proceso
JOIN (SELECT nro_tarjeta,
             TO_NUMBER(TO_CHAR(fecha_venc_cuota, 'YYYYMM')) AS periodo,
             ROUND(SUM(valor_cuota))                        AS valor_cuotas
      FROM SYN_CUOTA
      WHERE TO_CHAR(fecha_venc_cuota, 'YYYYMM') =
            TO_CHAR(ADD_MONTHS(SYSDATE, -33), 'YYYYMM')
      GROUP BY nro_tarjeta, TO_NUMBER(TO_CHAR(fecha_venc_cuota, 'YYYYMM'))) cuo
  ON cuo.nro_tarjeta = tar.nro_tarjeta
-- Saldo por pagar y último pago de cada tarjeta hasta el mes de proceso.
-- Un registro con monto 0 no es un pago: solo se usa su fecha cuando la
-- tarjeta no tiene ningún pago con monto.
LEFT JOIN (SELECT pm.nro_tarjeta,
                  ROUND(SUM(pm.saldo_por_pagar)) AS saldo_pendiente,
                  NVL(MAX(CASE WHEN pm.monto_pagado > 0 THEN pm.fecha_pago END),
                      MAX(pm.fecha_pago))        AS fecha_ultimo_pago
           FROM SYN_PAGO_MENSUAL pm
           WHERE pm.anno_mes_pago <=
                 TO_NUMBER(TO_CHAR(ADD_MONTHS(SYSDATE, -33), 'YYYYMM'))
           GROUP BY pm.nro_tarjeta) pag
  ON pag.nro_tarjeta = tar.nro_tarjeta
ORDER BY FECHA_PROCESO, VALOR_TOTAL_PAGAR_MES;

COMMIT;

-- Autoriza a PRY2205_EFT_CON a ver el informe
GRANT SELECT ON SYN_COBRO_MENSUAL TO PRY2205_EFT_CON;

-- Comprobación: 20 filas
SELECT *
FROM SYN_COBRO_MENSUAL
ORDER BY fecha_proceso, valor_total_pagar_mes;


-- 5. USUARIO PRY2205_EFT_CON

SHOW USER

-- CASO 2: CONSULTA DEL INFORME
SELECT fecha_proceso              AS FECHA_PROCESO,
       nro_tarjeta                AS NRO_TARJETA,
       run_cliente                AS RUN_CLIENTE,
       nombre_cliente             AS NOMBRE_CLIENTE,
       cupo_total_asignado        AS CUPO_TOTAL_ASIGNADO,
       cupo_disponible_antes_pago AS CUPO_DISPONIBLE_ANTES_PAGO,
       valor_pago_mes             AS VALOR_PAGO_MES,
       saldo_pago_mes_ant         AS SALDO_PAGO_MES_ANT,
       valor_total_pagar_mes      AS VALOR_TOTAL_PAGAR_MES,
       cupo_disponible_dp_pago    AS CUPO_DISPONIBLE_DP_PAGO,
       TO_CHAR(fecha_ultimo_pago, 'DD/MM/YY') AS FECHA_ULTIMO_PAGO
FROM SYN_COBRO_MENSUAL
ORDER BY fecha_proceso, valor_total_pagar_mes;

-- Demostración del menor privilegio: debe fallar, no tiene permiso
-- SELECT * FROM SYN_CLIENTE;


-- 6. USUARIO PRY2205_EFT

SHOW USER

-- CASO 3.1: CREACIÓN DE VISTA
CREATE OR REPLACE VIEW VW_INFO_CLIENTE_COMPLETA AS
SELECT ROW_NUMBER() OVER (ORDER BY cli.numrun)           AS NRO,
       LPAD(REPLACE(TO_CHAR(cli.numrun, 'FM99,999,999'), ',', '.')
            || '-' || cli.dvrun, 12)                     AS RUN_CLIENTE,
       INITCAP(TRIM(cli.pnombre) || ' ' || TRIM(cli.appaterno))
                                                         AS NOMBRE_CLIENTE,
       tip.nombre_tipo_cliente                           AS NOMBRE_TIPO_CLIENTE,
       INITCAP(pro.nombre_prof_ofic)                     AS PROFESION,
       com.nombre_comuna                                 AS NOMBRE_COMUNA,
       reg.nombre_region                                 AS NOMBRE_REGION,
       CASE
         WHEN cli.cod_tipo_cliente BETWEEN 10 AND 20 THEN 'ALTO INGRESO'
         WHEN cli.cod_tipo_cliente = 30              THEN 'MEDIO INGRESO'
         ELSE 'BAJO INGRESO'
       END                                               AS SEGMENTO_INGRESO,
       NVL(tar.nro_tarjeta, 0)                           AS NUMERO_TARJETA
FROM SYN_CLIENTE cli
JOIN PRIV_TIPO_CLIENTE tip
  ON tip.cod_tipo_cliente = cli.cod_tipo_cliente
JOIN PRIV_PROFESION pro
  ON pro.cod_prof_ofic = cli.cod_prof_ofic
JOIN PRIV_COMUNA com
  ON com.cod_region    = cli.cod_region
 AND com.cod_provincia = cli.cod_provincia
 AND com.cod_comuna    = cli.cod_comuna
JOIN PRIV_REGION reg
  ON reg.cod_region = com.cod_region
-- Una sola tarjeta por cliente. LEFT JOIN conserva a los clientes sin
-- tarjeta, que se muestran con 0
LEFT JOIN (SELECT numrun,
                  MIN(nro_tarjeta) AS nro_tarjeta
           FROM SYN_TARJETA
           GROUP BY numrun) tar
  ON tar.numrun = cli.numrun
ORDER BY NRO;

-- Sinónimo público de la vista, porque la usará otro usuario
CREATE PUBLIC SYNONYM SYN_INFO_CLIENTE FOR PRY2205_EFT.VW_INFO_CLIENTE_COMPLETA;

-- Permiso de consulta para PRY2205_EFT_CON, entregado mediante su rol.
-- No necesita permisos sobre las tablas que hay detrás de la vista.
GRANT SELECT ON SYN_INFO_CLIENTE TO PRY2205_ROL_C;

-- Comprobación: 130 filas
SELECT * FROM VW_INFO_CLIENTE_COMPLETA;


-- CASO 3.2: CREACIÓN DE ÍNDICES

-- Para repetir la demostración, descomentar:
-- DROP INDEX IDX_TARJETA_CLI_NRO;
-- DROP INDEX IDX_CLIENTE_INFO;

-- Plan de ejecución ANTES de los índices
-- (también se puede ver con F10 sobre el SELECT de la vista)
EXPLAIN PLAN FOR
SELECT * FROM VW_INFO_CLIENTE_COMPLETA;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- La vista lee todos los clientes, por lo que un índice en una sola
-- columna no evitaría recorrer la tabla. Se crean índices compuestos que
-- contienen TODAS las columnas que la vista necesita: así Oracle puede leer
-- solo el índice, que es más pequeño que la tabla.
-- Los índices se crean sobre la tabla real (no se admite un sinónimo).

CREATE INDEX IDX_TARJETA_CLI_NRO
ON TARJETA_CLIENTE (numrun, nro_tarjeta);

CREATE INDEX IDX_CLIENTE_INFO
ON CLIENTE (numrun, dvrun, pnombre, appaterno, cod_region, cod_provincia,
            cod_comuna, cod_prof_ofic, cod_tipo_cliente);

-- Plan de ejecución DESPUÉS de los índices
-- TARJETA_CLIENTE y CLIENTE deben cambiar de TABLE ACCESS FULL a un acceso
-- por índice (INDEX FULL SCAN o INDEX FAST FULL SCAN)
EXPLAIN PLAN FOR
SELECT * FROM VW_INFO_CLIENTE_COMPLETA;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- Comprobación de los índices creados
SELECT index_name, table_name, column_name, column_position
FROM user_ind_columns
WHERE index_name LIKE 'IDX%'
ORDER BY index_name, column_position;

-- 7. USUARIO PRY2205_EFT_CON

SHOW USER

-- CASO 3.1: CONSULTA DE LA VISTA
SELECT *
FROM SYN_INFO_CLIENTE
ORDER BY NRO;
