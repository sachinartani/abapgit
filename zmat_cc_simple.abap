*&---------------------------------------------------------------------*
*& Report ZMAT_CC_SIMPLE
*&---------------------------------------------------------------------*
*& Small material ALV with 6 objects from different clean core levels.
*& Every object below already ran without a dump in your system.
*&   A  released      : I_PRODUCT
*&   B  classicAPI    : CONVERSION_EXIT_MATN1_OUTPUT, CL_SALV_TABLE
*&   C  not released  : MARA, MARC (notToBeReleased), MAKT (not in repo)
*& States and successors: SAP/abap-atc-cr-cv-s4hc, read 16.12.2026.
*&---------------------------------------------------------------------*
REPORT zmat_cc_simple.

TYPES: BEGIN OF ty_mat,
         matnr      TYPE mara-matnr,
         matnr_out  TYPE c LENGTH 40,
         maktx      TYPE makt-maktx,
         mtart      TYPE mara-mtart,
         matkl      TYPE mara-matkl,
         meins      TYPE mara-meins,
         werks      TYPE marc-werks,
         dismm      TYPE marc-dismm,
         created_on TYPE d,
       END OF ty_mat.

TYPES: BEGIN OF ty_reg,
         level      TYPE c LENGTH 1,
         obj_type   TYPE c LENGTH 4,
         obj_name   TYPE c LENGTH 30,
         repo_state TYPE c LENGTH 16,
         successor  TYPE c LENGTH 90,
         remark     TYPE c LENGTH 30,
       END OF ty_reg.

DATA gt_mat TYPE STANDARD TABLE OF ty_mat WITH DEFAULT KEY.
DATA gt_reg TYPE STANDARD TABLE OF ty_reg WITH DEFAULT KEY.
DATA gv_matnr TYPE mara-matnr.
DATA gv_werks TYPE marc-werks.

SELECT-OPTIONS s_matnr FOR gv_matnr.
SELECT-OPTIONS s_werks FOR gv_werks.
PARAMETERS p_max TYPE i DEFAULT 200.
PARAMETERS r_mat RADIOBUTTON GROUP g1 DEFAULT 'X'.
PARAMETERS r_reg RADIOBUTTON GROUP g1.

START-OF-SELECTION.

  IF r_reg = abap_true.
    PERFORM build_register.
    PERFORM show USING 'Object register with released successors'
                 CHANGING gt_reg.
    RETURN.
  ENDIF.

  " Level C: direct table access MARA, MARC, MAKT
  SELECT m~matnr, m~mtart, m~matkl, m~meins,
         c~werks, c~dismm,
         t~maktx
    FROM mara AS m
    INNER JOIN marc AS c ON c~matnr = m~matnr
    LEFT OUTER JOIN makt AS t ON t~matnr = m~matnr
                             AND t~spras = @sy-langu
    WHERE m~matnr IN @s_matnr
      AND c~werks IN @s_werks
      AND m~lvorm = @space
    ORDER BY m~matnr, c~werks
    INTO CORRESPONDING FIELDS OF TABLE @gt_mat
    UP TO @p_max ROWS.

  IF gt_mat IS INITIAL.
    MESSAGE 'No materials found' TYPE 'S' DISPLAY LIKE 'W'.
    RETURN.
  ENDIF.

  " Level A: released CDS view I_PRODUCT
  DATA lr_prod TYPE RANGE OF mara-matnr.
  lr_prod = VALUE #( FOR m IN gt_mat
                     ( sign = 'I' option = 'EQ' low = m-matnr ) ).

  SELECT product, creationdate
    FROM i_product
    WHERE product IN @lr_prod
    INTO TABLE @DATA(lt_prod).

  LOOP AT gt_mat ASSIGNING FIELD-SYMBOL(<m>).
    ASSIGN lt_prod[ product = <m>-matnr ] TO FIELD-SYMBOL(<p>).
    IF sy-subrc = 0.
      <m>-created_on = <p>-creationdate.
    ENDIF.

    " Level B: classic function module
    CALL FUNCTION 'CONVERSION_EXIT_MATN1_OUTPUT'
      EXPORTING
        input  = <m>-matnr
      IMPORTING
        output = <m>-matnr_out.
  ENDLOOP.

  " Level B: CL_SALV_TABLE inside the form
  PERFORM show USING 'Material overview, clean core demo'
               CHANGING gt_mat.

FORM build_register.
  gt_reg = VALUE #(
    ( level = 'A' obj_type = 'DDLS' obj_name = 'I_PRODUCT'
      repo_state = 'released' successor = '-' )
    ( level = 'B' obj_type = 'FUNC' obj_name = 'CONVERSION_EXIT_MATN1_OUTPUT'
      repo_state = 'classicAPI' successor = 'none in repo' )
    ( level = 'B' obj_type = 'CLAS' obj_name = 'CL_SALV_TABLE'
      repo_state = 'classicAPI' successor = 'none in repo' )
    ( level = 'C' obj_type = 'TABL' obj_name = 'MARA'
      repo_state = 'notToBeReleased'
      successor = 'I_PRODUCT, I_PRODUCTPROCUREMENT, I_PRODUCTQM, I_PRODUCTSALES, I_PRODUCTSTORAGE_2' )
    ( level = 'C' obj_type = 'TABL' obj_name = 'MARC'
      repo_state = 'notToBeReleased'
      successor = 'I_PRODUCTPLANTBASIC, I_PRODUCTPLANTPROCUREMENT, I_PRODUCTSUPPLYPLANNING (+6)' )
    ( level = 'C' obj_type = 'TABL' obj_name = 'MAKT'
      repo_state = 'not in repo' successor = 'I_PRODUCTDESCRIPTION'
      remark = 'candidate, verify' ) ).
ENDFORM.

FORM show USING iv_title TYPE csequence
          CHANGING ct_table TYPE STANDARD TABLE.
  TRY.
      cl_salv_table=>factory(
        IMPORTING r_salv_table = DATA(lo_alv)
        CHANGING  t_table      = ct_table ).
      lo_alv->get_functions( )->set_all( abap_true ).
      lo_alv->get_display_settings( )->set_striped_pattern( abap_true ).
      lo_alv->get_display_settings( )->set_list_header( CONV #( iv_title ) ).
      lo_alv->get_columns( )->set_optimize( abap_true ).
      lo_alv->display( ).
    CATCH cx_salv_msg INTO DATA(lx).
      MESSAGE lx TYPE 'E'.
  ENDTRY.
ENDFORM.
