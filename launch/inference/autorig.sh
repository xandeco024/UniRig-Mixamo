#!/bin/bash
# autorig.sh - Pipeline completo de rigging UniRig
# Versão: 1.0
# Autor: Automatizado por Claude
# Data: 2025-11-06
#
# Este script automatiza todo o processo de rigging:
#   1. Gera skeleton (estrutura óssea)
#   2. Calcula skinning weights (pesos de vértices)
#   3. Faz merge com modelo original (texturas + rig)

#===========================================
# CONFIGURAÇÕES PADRÃO
#===========================================
SEED=12345
OUTPUT_DIR="results"
TMP_DIR="tmp"
FACES_TARGET=50000
CONFIG="configs/data/quick_inference.yaml"
SKELETON_TASK="configs/task/quick_inference_skeleton_articulationxl_ar_256.yaml"
SKIN_TASK="configs/task/quick_inference_unirig_skin.yaml"
ENABLE_MIXAMO="false"

#===========================================
# CORES PARA OUTPUT
#===========================================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

#===========================================
# FUNÇÕES AUXILIARES
#===========================================

# Função de ajuda
show_help() {
    cat << EOF
${CYAN}═══════════════════════════════════════════════════════════════${NC}
${GREEN}UniRig - Pipeline Automatizado de Rigging${NC}
${CYAN}═══════════════════════════════════════════════════════════════${NC}

${YELLOW}USO:${NC}
  autorig.sh --input <arquivo> [opções]

${YELLOW}DESCRIÇÃO:${NC}
  Pipeline completo de rigging UniRig:
    1. Gera skeleton (estrutura óssea)
    2. Calcula skinning weights
    3. Faz merge com modelo original

${YELLOW}PARÂMETROS:${NC}
  ${GREEN}--input${NC} <path>    Arquivo 3D de entrada (obrigatório)
                    Formatos: .glb, .fbx, .obj, .dae, .gltf, .vrm

  ${GREEN}--output${NC} <path>   Arquivo de saída (opcional)
                    Padrão: results/[nome]_rigged.glb

  ${GREEN}--seed${NC} <number>   Seed para randomização (opcional)
                    Padrão: 12345
                    Use diferentes seeds para variações de skeleton

  ${GREEN}--mixamo${NC}         Mapeia skeleton para formato Mixamo (opcional)
                    Gera arquivo GLB com nomes de bones Mixamo
                    Output: results/[nome]_mixamo.glb
                    Preserva texturas do modelo original

  ${GREEN}--help${NC}            Mostra esta mensagem

${YELLOW}EXEMPLOS:${NC}
  ${CYAN}# Uso básico${NC}
  bash autorig.sh --input /home/xandeco/models/hudymini.glb

  ${CYAN}# Com output customizado${NC}
  bash autorig.sh --input models/character.fbx --output results/char_rigged.glb

  ${CYAN}# Com seed diferente para variação${NC}
  bash autorig.sh --input models/character.fbx --seed 99999

  ${CYAN}# Com mapeamento para Mixamo${NC}
  bash autorig.sh --input models/character.fbx --mixamo

${YELLOW}ARQUIVOS CRIADOS:${NC}
  results/[nome]/skeleton.fbx          - Skeleton para visualização
  results/[nome]/predict_skeleton.npz  - Dados skeleton (intermediário)
  results/[nome]/result_fbx.fbx        - Skin com weights (intermediário)
  results/[nome]/predict_skin.npz      - Dados skin (intermediário)
  ${GREEN}results/[nome]_rigged.glb${NC}            - ${GREEN}RESULTADO FINAL${NC}

${YELLOW}TEMPO ESTIMADO (RTX 2060 Super):${NC}
  Skeleton:  ~20-30 segundos
  Skinning:  ~30-45 segundos
  Merge:     ~5-10 segundos
  ${GREEN}Total:     ~1-2 minutos${NC}

${YELLOW}LOGS:${NC}
  Log completo salvo em: /tmp/autorig_<timestamp>.log

${CYAN}═══════════════════════════════════════════════════════════════${NC}
EOF
}

# Função de log com timestamp
log() {
    local color=$1
    shift
    echo -e "${color}[$(date '+%H:%M:%S')]${NC} $*"
}

# Função de erro
error_exit() {
    log "$RED" "❌ ERRO: $1"
    log "$YELLOW" "Verifique o log para mais detalhes: $LOG_FILE"
    exit 1
}

# Validação de arquivo
validate_file() {
    local file=$1

    if [[ ! -f "$file" ]]; then
        error_exit "Arquivo não encontrado: $file"
    fi

    local ext="${file##*.}"
    local valid_exts="obj fbx FBX dae glb gltf vrm"
    if [[ ! " $valid_exts " =~ " $ext " ]]; then
        error_exit "Extensão inválida: .$ext (suportadas: $valid_exts)"
    fi

    if [[ ! -s "$file" ]]; then
        error_exit "Arquivo vazio: $file"
    fi
}

# Verificação de sucesso
check_success() {
    local step=$1
    local expected_file=$2
    local exit_code=$3

    if [[ $exit_code -ne 0 ]]; then
        error_exit "Falha na etapa: $step (exit code: $exit_code)"
    fi

    if [[ -n "$expected_file" && ! -f "$expected_file" ]]; then
        error_exit "Arquivo esperado não foi criado: $expected_file"
    fi

    log "$GREEN" "✓ $step completado com sucesso"
}

#===========================================
# PARSING DE ARGUMENTOS
#===========================================
INPUT_FILE=""
OUTPUT_FILE=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --input)
            INPUT_FILE="$2"
            shift 2
            ;;
        --output)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        --seed)
            SEED="$2"
            shift 2
            ;;
        --mixamo)
            ENABLE_MIXAMO="true"
            shift
            ;;
        --help|-h)
            show_help
            exit 0
            ;;
        *)
            echo -e "${RED}Parâmetro desconhecido: $1${NC}"
            echo -e "${YELLOW}Use --help para ver os parâmetros disponíveis${NC}"
            exit 1
            ;;
    esac
done

#===========================================
# VALIDAÇÃO DE ENTRADA
#===========================================
if [[ -z "$INPUT_FILE" ]]; then
    echo -e "${RED}Erro: Parâmetro --input é obrigatório${NC}"
    echo -e "${YELLOW}Use --help para ver os parâmetros disponíveis${NC}"
    exit 1
fi

# Converter para path absoluto
INPUT_FILE=$(realpath "$INPUT_FILE" 2>/dev/null)
if [[ $? -ne 0 ]]; then
    echo -e "${RED}Erro: Não foi possível resolver o path: $INPUT_FILE${NC}"
    exit 1
fi

validate_file "$INPUT_FILE"

# Extrair nome base
BASENAME=$(basename "$INPUT_FILE")
MODELNAME="${BASENAME%.*}"

# Definir output padrão se não fornecido
if [[ -z "$OUTPUT_FILE" ]]; then
    if [[ "$ENABLE_MIXAMO" == "true" ]]; then
        OUTPUT_FILE="$OUTPUT_DIR/${MODELNAME}_mixamo.glb"
    else
        OUTPUT_FILE="$OUTPUT_DIR/${MODELNAME}_rigged.glb"
    fi
fi

# Calcular paths intermediários
SKELETON_OUTPUT="$OUTPUT_DIR/${MODELNAME}_skeleton.fbx"
SKIN_OUTPUT="$OUTPUT_DIR/${MODELNAME}_skin.fbx"

# Se Mixamo está habilitado, merge para arquivo temporário
if [[ "$ENABLE_MIXAMO" == "true" ]]; then
    MERGE_OUTPUT="$OUTPUT_DIR/${MODELNAME}_rigged.glb"
else
    MERGE_OUTPUT="$OUTPUT_FILE"
fi

#===========================================
# VERIFICAÇÃO DO AMBIENTE
#===========================================
# Verificar se estamos no diretório correto
if [[ ! -d "launch/inference" ]]; then
    echo -e "${RED}Erro: Execute este script do diretório raiz do UniRig${NC}"
    echo -e "${YELLOW}Exemplo: cd ~/UniRig && bash launch/inference/autorig.sh --input file.glb${NC}"
    exit 1
fi

# Criar diretórios necessários
mkdir -p "$OUTPUT_DIR"
mkdir -p "$TMP_DIR"

#===========================================
# INÍCIO DO PIPELINE
#===========================================
START_TIME=$(date +%s)
LOG_FILE="/tmp/autorig_$(date +%Y%m%d_%H%M%S).log"

# Header
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}           UniRig - Pipeline Automatizado${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${YELLOW}Input:${NC}  $INPUT_FILE"
echo -e "${YELLOW}Output:${NC} $OUTPUT_FILE"
echo -e "${YELLOW}Seed:${NC}   $SEED"
echo -e "${YELLOW}Log:${NC}    $LOG_FILE"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo ""

# Iniciar logging em arquivo
exec > >(tee -a "$LOG_FILE") 2>&1

#===========================================
# ETAPA 1: SKELETON GENERATION
#===========================================
TOTAL_STAGES=3
if [[ "$ENABLE_MIXAMO" == "true" ]]; then
    TOTAL_STAGES=4
fi

log "$BLUE" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
log "$BLUE" "[1/$TOTAL_STAGES] Gerando skeleton (estrutura óssea)..."
log "$BLUE" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

STEP1_START=$(date +%s)

bash launch/inference/generate_skeleton.sh \
    --input "$INPUT_FILE" \
    --output "$SKELETON_OUTPUT" \
    --seed "$SEED" \
    --config "$CONFIG" \
    --skeleton_task "$SKELETON_TASK" \
    --faces_target_count "$FACES_TARGET"

STEP1_EXIT=$?
STEP1_END=$(date +%s)
STEP1_TIME=$((STEP1_END - STEP1_START))

check_success "Skeleton generation" "$SKELETON_OUTPUT" $STEP1_EXIT

log "$GREEN" "Tempo da etapa 1: ${STEP1_TIME}s"
echo ""

#===========================================
# ETAPA 2: SKINNING GENERATION
#===========================================
log "$BLUE" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
log "$BLUE" "[2/$TOTAL_STAGES] Gerando skinning weights (pesos de vértices)..."
log "$BLUE" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

STEP2_START=$(date +%s)

bash launch/inference/generate_skin.sh \
    --input "$SKELETON_OUTPUT" \
    --output "$SKIN_OUTPUT" \
    --seed "$SEED" \
    --config "$CONFIG" \
    --skin_task "$SKIN_TASK"

STEP2_EXIT=$?
STEP2_END=$(date +%s)
STEP2_TIME=$((STEP2_END - STEP2_START))

check_success "Skinning generation" "$SKIN_OUTPUT" $STEP2_EXIT

log "$GREEN" "Tempo da etapa 2: ${STEP2_TIME}s"
echo ""

#===========================================
# ETAPA 3: MERGE
#===========================================
log "$BLUE" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
log "$BLUE" "[3/$TOTAL_STAGES] Fazendo merge com modelo original (texturas + rig)..."
log "$BLUE" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

STEP3_START=$(date +%s)

bash launch/inference/merge.sh \
    --source "$SKIN_OUTPUT" \
    --target "$INPUT_FILE" \
    --output "$MERGE_OUTPUT"

STEP3_EXIT=$?
STEP3_END=$(date +%s)
STEP3_TIME=$((STEP3_END - STEP3_START))

check_success "Merge" "$MERGE_OUTPUT" $STEP3_EXIT

log "$GREEN" "Tempo da etapa 3: ${STEP3_TIME}s"
echo ""

#===========================================
# ETAPA 4: MIXAMO MAPPING (OPCIONAL)
#===========================================
if [[ "$ENABLE_MIXAMO" == "true" ]]; then
    log "$BLUE" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    log "$BLUE" "[4/4] Mapeando skeleton para formato Mixamo..."
    log "$BLUE" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    STEP4_START=$(date +%s)

    bash launch/inference/map_mixamo.sh \
        --input "$MERGE_OUTPUT" \
        --output "$OUTPUT_FILE"

    STEP4_EXIT=$?
    STEP4_END=$(date +%s)
    STEP4_TIME=$((STEP4_END - STEP4_START))

    check_success "Mixamo mapping" "$OUTPUT_FILE" $STEP4_EXIT

    log "$GREEN" "Tempo da etapa 4: ${STEP4_TIME}s"
    echo ""
fi

#===========================================
# FINALIZAÇÃO
#===========================================
END_TIME=$(date +%s)
TOTAL_TIME=$((END_TIME - START_TIME))

# Validação final
if [[ -f "$OUTPUT_FILE" ]]; then
    SIZE=$(du -h "$OUTPUT_FILE" | cut -f1)
    OUTPUT_REALPATH=$(realpath "$OUTPUT_FILE")
else
    error_exit "Arquivo final não foi criado: $OUTPUT_FILE"
fi

# Mensagem de sucesso
echo ""
log "$GREEN" "═══════════════════════════════════════════════════════════════"
log "$GREEN" "✓✓✓ Pipeline completado com sucesso! ✓✓✓"
log "$GREEN" "═══════════════════════════════════════════════════════════════"
echo ""
log "$CYAN" "📊 ESTATÍSTICAS:"
log "$YELLOW" "   Skeleton:  ${STEP1_TIME}s"
log "$YELLOW" "   Skinning:  ${STEP2_TIME}s"
log "$YELLOW" "   Merge:     ${STEP3_TIME}s"
if [[ "$ENABLE_MIXAMO" == "true" ]]; then
    log "$YELLOW" "   Mixamo:    ${STEP4_TIME}s"
fi
log "$GREEN" "   Total:     ${TOTAL_TIME}s"
echo ""
log "$CYAN" "📁 RESULTADO FINAL:"
log "$GREEN" "   Arquivo:   $OUTPUT_REALPATH"
log "$GREEN" "   Tamanho:   $SIZE"
echo ""
log "$CYAN" "📋 ARQUIVOS INTERMEDIÁRIOS:"
log "$YELLOW" "   Skeleton:  $SKELETON_OUTPUT"
log "$YELLOW" "   Skin:      $SKIN_OUTPUT"
echo ""
log "$CYAN" "📝 LOG COMPLETO:"
log "$YELLOW" "   $LOG_FILE"
echo ""
log "$GREEN" "═══════════════════════════════════════════════════════════════"

exit 0
