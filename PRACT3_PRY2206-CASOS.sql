--CASO N°1:

SHOW USER;


TRUNCATE TABLE pago_moroso;

--VARIABLE BIND 
VAR  p_anio_ref NUMBER;

--EJECUCION DE VARIABLES

EXEC  :p_anio_ref := 2026;


DECLARE

v_run NUMBER;
v_dv VARCHAR2(1);
v_nombre VARCHAR2(100);
v_ate NUMBER; 
v_vencimiento DATE;
v_pago DATE;
v_morosidad NUMBER;
v_especialidad VARCHAR2(50);
v_total NUMBER;


--DECLARAR EL CURSOR
CURSOR cr_paciente IS
SELECT 
p.pac_run AS PAC_RUN,
p.dv_run AS PAC_DV_RUN,
(p.pnombre || ' ' ||p.snombre || ' ' ||p.apaterno || ' ' || p.amaterno) AS PAC_NOMBRE,
pa.ate_id AS ATE_ID,
pa.fecha_venc_pago AS FECHA_VENC_PAGO,
pa.fecha_pago AS FECHA_PAGO,
TRUNC(pa.fecha_pago - pa.fecha_venc_pago) AS DIAS_MOROSIDAD,
e.nombre AS ESPECIALIDAD_ATENCION,
TRUNC(pa.fecha_pago - pa.fecha_venc_pago)*
CASE
  WHEN e.nombre IN  ('Cirugía General','Dermatología') THEN 1450
   WHEN e.nombre = 'Ortopedia y Traumatología' THEN 1300
        WHEN e.nombre IN ('Inmunología','Otorrinolaringología') THEN 1950
        WHEN e.nombre IN ('Fisiatría','Medicina Interna') THEN 2500
        WHEN e.nombre = 'Medicina General' THEN 1850
        WHEN e.nombre = 'Neurología' THEN 2500
        WHEN e.nombre IN ('Cirugía Digestiva','Reumatología') THEN 2750
        ELSE 2000
END AS MONTO_MULTA

FROM paciente p
JOIN atencion a ON (p.pac_run = a.pac_run)
JOIN pago_atencion pa ON (a.ate_id = pa.ate_id)
JOIN especialidad e ON (a.esp_id = e.esp_id)
WHERE  EXTRACT(YEAR FROM pa.fecha_pago) =: p_anio_ref -1
AND pa.fecha_pago > pa.fecha_venc_pago
ORDER BY pa.fecha_venc_pago ASC,
         p.apaterno ASC;


BEGIN 
--RECORREMOS EL CURSOR

FOR reg_paciente IN cr_paciente LOOP

        INSERT INTO pago_moroso
        VALUES (
           reg_paciente.pac_run,
           reg_paciente.pac_dv_run,
           reg_paciente.pac_nombre,
           reg_paciente.ate_id,
           reg_paciente.fecha_venc_pago,
           reg_paciente.fecha_pago,
           reg_paciente.dias_morosidad,
           reg_paciente.especialidad_atencion,
           reg_paciente.MONTO_MULTA
        );

    END LOOP;

END;
/

SELECT * FROM pago_moroso;



--CASO N°2:

TRUNCATE TABLE medico_servicio_comunidad;

--VARIABLE BIND 
VAR  p_anio_ref NUMBER;

--EJECUCION DE VARIABLES

EXEC  :p_anio_ref := 2026;


DECLARE

v_destinacion VARCHAR2(50);
   
   
--DECLARAR EL CURSOR

CURSOR cr_unidad IS
SELECT uni_id, nombre
FROM unidad
ORDER BY nombre ASC;


CURSOR cr_medico(p_uni_id NUMBER) IS
SELECT 
m.med_run,
(m.pnombre || ' ' ||m.snombre || ' ' ||m.apaterno || ' ' || m.amaterno) AS NOMBRE_MEDICO,
COUNT(a.ate_id) AS TOTAL_ATENCIONES

FROM medico m
LEFT JOIN atencion a ON (m.med_run = a.med_run)
AND EXTRACT(YEAR FROM a.fecha_atencion) = :p_anio_ref - 1
    WHERE m.uni_id = p_uni_id
GROUP BY  m.med_run, m.pnombre, m.snombre, m.apaterno, m.amaterno
ORDER BY m.apaterno;


BEGIN

--RECORREMOS EL CURSOR

FOR reg_u IN cr_unidad LOOP

FOR reg_medico IN cr_medico(reg_u.uni_id) LOOP

IF 
   UPPER(reg_u.nombre) LIKE '%ADULTO%'
OR UPPER(reg_u.nombre) LIKE '%AMBULATORIA%' 
         THEN v_destinacion := 'Servicio de Atención Primaria de Urgencia (SAPU)';

ELSIF 
    UPPER(reg_u.nombre) LIKE '%URGENCIA%' 
THEN
   IF reg_medico.total_atenciones <= 3 
        THEN v_destinacion := 'Servicio de Atención Primaria de Urgencia (SAPU)';
ELSE v_destinacion := 'Hospitales del área de la Salud Pública';
   
END IF;

ELSIF 
  (UPPER(reg_u.nombre) LIKE '%CIRUG%')
   AND reg_medico.total_atenciones > 3 
       THEN v_destinacion := 'Hospitales del área de la Salud Pública';

ELSIF  
   UPPER(reg_u.nombre) LIKE '%PSIQUI%' 
       THEN v_destinacion := 'Centros de Salud Familiar (CESFAM)';

ELSE v_destinacion := 'Consultorios Generales';

END IF;


INSERT INTO medico_servicio_comunidad
( unidad, run_medico, nombre_medico, total_aten_medicas, destinacion)
VALUES
( reg_u.nombre, reg_medico.med_run, reg_medico.nombre_medico, reg_medico.total_atenciones, v_destinacion);


 END LOOP;

END LOOP;


END;
/

SELECT * FROM medico_servicio_comunidad;

