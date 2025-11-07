# Plano: Script de Automação UniRig Pipeline

**Data**: 2025-11-06
**Objetivo**: Criar script bash que executa automaticamente todo o pipeline de rigging (skeleton → skin → merge)
**Arquivo alvo**: hudymini.glb (1.2MB) em `/home/xandeco/models/`

---

## 1. Resumo Executivo

Criar `autorig.sh` que recebe um modelo 3D e automaticamente:
1. Gera skeleton (estrutura óssea)
2. Calcula skinning weights (pesos de vértices)
3. Faz merge com modelo original (texturas + rig)

**Resultado**: Modelo completamente rigged em formato GLB/FBX

---

## 2. Análise do Pipeline Existente

### 2.1. Estrutura Atual (Manual)

```bash
# Etapa 1: Skeleton
bash launch/inference/generate_skeleton.sh \
  --input examples/giraffe.glb \
  --output results/giraffe_skeleton.fbx

# Etapa 2: Skinning
bash launch/inference/generate_skin.sh \
  --input results/giraffe_skeleton.fbx \
  --output results/giraffe_skin.fbx

# Etapa 3: Merge
bash launch/inference/merge.sh \
  --source results/giraffe_skin.fbx \
  --target examples/giraffe.glb \
  --output results/giraffe_rigged.glb
```

### 2.2. Scripts Existentes

#### `generate_skeleton.sh`
- **Função**: Gera estrutura óssea
- **Input**: Modelo 3D (.glb, .fbx, .obj, .dae, .gltf, .vrm)
- **Output**: `skeleton.fbx` + `predict_skeleton.npz`
- **Tempo**: ~20-30s
- **Parâmetros**:
  - `--input` (obrigatório)
  - `--output` (obrigatório)
  - `--seed` (padrão: 12345)
  - `--faces_target_count` (padrão: 50000)
  - `--config` (padrão: configs/data/quick_inference.yaml)
  - `--skeleton_task` (padrão: configs/task/quick_inference_skeleton_articulationxl_ar_256.yaml)

#### `generate_skin.sh`
- **Função**: Calcula pesos de skinning
- **Input**: Skeleton FBX do passo anterior
- **Output**: `result_fbx.fbx` + `predict_skin.npz`
- **Tempo**: ~30-45s
- **Dependência**: Requer `predict_skeleton.npz` da etapa anterior
- **Parâmetros**:
  - `--input` (obrigatório)
  - `--output` (obrigatório)
  - `--seed` (padrão: 12345)
  - `--skin_task` (padrão: configs/task/quick_inference_unirig_skin.yaml)
  - `--data_name` (padrão: raw_data.npz)

#### `merge.sh`
- **Função**: Combina rig com texturas originais
- **Input**: `result_fbx.fbx` (source) + modelo original (target)
- **Output**: Modelo rigged final (.glb ou .fbx)
- **Tempo**: ~5-10s
- **Parâmetros**:
  - `--source` (obrigatório) - arquivo com rig
  - `--target` (obrigatório) - modelo original
  - `--output` (obrigatório) - arquivo final

### 2.3. Fluxo de Arquivos

```
INPUT: hudymini.glb (1.2MB)
   ↓
[STAGE 1: SKELETON]
   ├─ extract.sh → tmp/hudymini/raw_data.npz (mesh extraído)
   ├─ run.py (skeleton task) → results/hudymini/predict_skeleton.npz
   └─ Output: results/hudymini/skeleton.fbx
   ↓
[STAGE 2: SKINNING]
   ├─ extract.sh → tmp/hudymini_skeleton/raw_data.npz
   ├─ run.py (skin task, lê predict_skeleton.npz) → results/hudymini/predict_skin.npz
   └─ Output: results/hudymini/result_fbx.fbx ⭐ (usado no merge)
   ↓
[STAGE 3: MERGE]
   └─ merge.py (source=result_fbx.fbx, target=hudymini.glb)
      └─ Output: results/hudymini_rigged.glb 🎯 FINAL
```

### 2.4. Arquivos Intermediários

| Arquivo | Criado por | Usado por | Pode deletar? |
|---------|-----------|-----------|---------------|
| `tmp/[model]/raw_data.npz` | extract.sh | skeleton gen | Sim* |
| `predict_skeleton.npz` | skeleton gen | skin gen | **NÃO** |
| `skeleton.fbx` | skeleton gen | visualização | Sim |
| `tmp/[skeleton]/raw_data.npz` | extract.sh | skin gen | Sim* |
| `predict_skin.npz` | skin gen | - | Sim |
| `result_fbx.fbx` | skin gen | merge | **NÃO** |

\* Deletar impede reprocessamento

---

## 3. Requisitos do Script

### 3.1. Preferências do Usuário
- ✅ **Execução automática total**: Sem pausas entre etapas
- ✅ **Manter arquivos intermediários**: Para debug/reprocessamento
- ✅ **Apenas um arquivo**: Sem batch mode
- ✅ **Parâmetro configurável**: `--seed` para randomização

### 3.2. Funcionalidades Obrigatórias

#### Validação de Entrada
- [ ] Verificar se arquivo de input existe
- [ ] Validar extensão suportada (.glb, .fbx, .obj, .dae, .gltf, .vrm)
- [ ] Verificar se não é arquivo vazio

#### Gerenciamento de Paths
- [ ] Extrair nome base do arquivo automaticamente
- [ ] Calcular paths intermediários consistentes
- [ ] Criar diretórios necessários (`results/`, `tmp/`)
- [ ] Inferir output path se não fornecido

#### Verificação de Erros
- [ ] Checar exit code (`$?`) após cada etapa
- [ ] Verificar se arquivos esperados foram criados
- [ ] Parar execução se etapa falhar
- [ ] Mostrar mensagem de erro clara

#### Logging
- [ ] Timestamp de início/fim de cada etapa
- [ ] Progresso visual (etapa 1/3, 2/3, 3/3)
- [ ] Salvar log completo em arquivo
- [ ] Colorização: verde=sucesso, vermelho=erro, amarelo=aviso

#### Parâmetros
- [ ] `--input <path>` (obrigatório)
- [ ] `--output <path>` (opcional, padrão: results/[nome]_rigged.glb)
- [ ] `--seed <number>` (opcional, padrão: 12345)
- [ ] `--help` (mostrar uso)

---

## 4. Design do Script `autorig.sh`

### 4.1. Localização
```
/home/xandeco/UniRig/launch/inference/autorig.sh
```

### 4.2. Estrutura do Script

```bash
#!/bin/bash
# autorig.sh - Pipeline completo de rigging UniRig
# Versão: 1.0
# Autor: Automatizado por Claude
# Data: 2025-11-06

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

#===========================================
# CORES PARA OUTPUT
#===========================================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

#===========================================
# FUNÇÕES AUXILIARES
#===========================================

# Função de ajuda
show_help() {
    cat << EOF
Uso: autorig.sh --input <arquivo> [opções]

Pipeline completo de rigging UniRig:
  1. Gera skeleton (estrutura óssea)
  2. Calcula skinning weights
  3. Faz merge com modelo original

PARÂMETROS:
  --input <path>    Arquivo 3D de entrada (obrigatório)
                    Formatos: .glb, .fbx, .obj, .dae, .gltf, .vrm

  --output <path>   Arquivo de saída (opcional)
                    Padrão: results/[nome]_rigged.glb

  --seed <number>   Seed para randomização (opcional)
                    Padrão: 12345
                    Use diferentes seeds para variações

  --help            Mostra esta mensagem

EXEMPLO:
  bash autorig.sh --input /home/xandeco/models/hudymini.glb
  bash autorig.sh --input models/character.fbx --output results/char_rigged.glb --seed 42

ARQUIVOS CRIADOS:
  results/[nome]/skeleton.fbx          - Skeleton visualização
  results/[nome]/predict_skeleton.npz  - Dados skeleton
  results/[nome]/result_fbx.fbx        - Skin com weights
  results/[nome]/predict_skin.npz      - Dados skin
  results/[nome]_rigged.glb            - RESULTADO FINAL

TEMPO ESTIMADO:
  Skeleton: ~20-30 segundos
  Skinning: ~30-45 segundos
  Merge:    ~5-10 segundos
  Total:    ~1-2 minutos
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
    exit 1
}

# Validação de arquivo
validate_file() {
    local file=$1
    [[ ! -f "$file" ]] && error_exit "Arquivo não encontrado: $file"

    local ext="${file##*.}"
    local valid_exts="obj fbx FBX dae glb gltf vrm"
    [[ ! " $valid_exts " =~ " $ext " ]] && error_exit "Extensão inválida: .$ext (suportadas: $valid_exts)"

    [[ ! -s "$file" ]] && error_exit "Arquivo vazio: $file"
}

# Verificação de sucesso
check_success() {
    local step=$1
    local expected_file=$2

    if [[ $? -ne 0 ]]; then
        error_exit "Falha na etapa: $step"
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
        --help)
            show_help
            exit 0
            ;;
        *)
            error_exit "Parâmetro desconhecido: $1 (use --help)"
            ;;
    esac
done

#===========================================
# VALIDAÇÃO DE ENTRADA
#===========================================
[[ -z "$INPUT_FILE" ]] && error_exit "Parâmetro --input é obrigatório (use --help)"
INPUT_FILE=$(realpath "$INPUT_FILE")
validate_file "$INPUT_FILE"

# Extrair nome base
BASENAME=$(basename "$INPUT_FILE")
MODELNAME="${BASENAME%.*}"

# Definir output padrão se não fornecido
if [[ -z "$OUTPUT_FILE" ]]; then
    OUTPUT_FILE="$OUTPUT_DIR/${MODELNAME}_rigged.glb"
fi

# Calcular paths intermediários
SKELETON_OUTPUT="$OUTPUT_DIR/${MODELNAME}_skeleton.fbx"
SKIN_OUTPUT="$OUTPUT_DIR/${MODELNAME}_skin.fbx"
NPZ_SKELETON="$OUTPUT_DIR/$MODELNAME/predict_skeleton.npz"
FBX_SKIN="$OUTPUT_DIR/$MODELNAME/result_fbx.fbx"

#===========================================
# INÍCIO DO PIPELINE
#===========================================
START_TIME=$(date +%s)
LOG_FILE="/tmp/autorig_$(date +%Y%m%d_%H%M%S).log"

log "$BLUE" "================================================"
log "$BLUE" "       UniRig - Pipeline Automatizado"
log "$BLUE" "================================================"
log "$YELLOW" "Input:  $INPUT_FILE"
log "$YELLOW" "Output: $OUTPUT_FILE"
log "$YELLOW" "Seed:   $SEED"
log "$YELLOW" "Log:    $LOG_FILE"
log "$BLUE" "================================================"

exec > >(tee -a "$LOG_FILE") 2>&1

#===========================================
# ETAPA 1: SKELETON GENERATION
#===========================================
log "$BLUE" "\n[1/3] Gerando skeleton..."

bash launch/inference/generate_skeleton.sh \
    --input "$INPUT_FILE" \
    --output "$SKELETON_OUTPUT" \
    --seed "$SEED" \
    --config "$CONFIG" \
    --skeleton_task "$SKELETON_TASK" \
    --faces_target_count "$FACES_TARGET" \
    --npz_dir "$TMP_DIR"

check_success "Skeleton generation" "$SKELETON_OUTPUT"
check_success "Skeleton NPZ" "$NPZ_SKELETON"

#===========================================
# ETAPA 2: SKINNING GENERATION
#===========================================
log "$BLUE" "\n[2/3] Gerando skinning weights..."

bash launch/inference/generate_skin.sh \
    --input "$SKELETON_OUTPUT" \
    --output "$SKIN_OUTPUT" \
    --seed "$SEED" \
    --config "$CONFIG" \
    --skin_task "$SKIN_TASK" \
    --npz_dir "$TMP_DIR"

check_success "Skinning generation" "$SKIN_OUTPUT"
check_success "Skin FBX for merge" "$FBX_SKIN"

#===========================================
# ETAPA 3: MERGE
#===========================================
log "$BLUE" "\n[3/3] Fazendo merge com modelo original..."

bash launch/inference/merge.sh \
    --source "$FBX_SKIN" \
    --target "$INPUT_FILE" \
    --output "$OUTPUT_FILE"

check_success "Merge" "$OUTPUT_FILE"

#===========================================
# FINALIZAÇÃO
#===========================================
END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))

log "$GREEN" "\n================================================"
log "$GREEN" "✓ Pipeline completado com sucesso!"
log "$GREEN" "================================================"
log "$YELLOW" "Tempo total: ${ELAPSED}s"
log "$YELLOW" "Arquivo final: $OUTPUT_FILE"
log "$YELLOW" "Log salvo em: $LOG_FILE"
log "$GREEN" "================================================"

# Validação final
if [[ -f "$OUTPUT_FILE" ]]; then
    SIZE=$(du -h "$OUTPUT_FILE" | cut -f1)
    log "$GREEN" "Tamanho do arquivo: $SIZE"
else
    error_exit "Arquivo final não foi criado: $OUTPUT_FILE"
fi
```

### 4.3. Uso Esperado

#### Uso Básico (hudymini)
```bash
cd /home/xandeco/UniRig
bash launch/inference/autorig.sh --input /home/xandeco/models/hudymini.glb
```

Resultado:
- Output: `results/hudymini_rigged.glb`
- Seed: 12345 (padrão)

#### Uso com Seed Customizado
```bash
bash launch/inference/autorig.sh \
  --input /home/xandeco/models/hudymini.glb \
  --seed 99999
```

Resultado:
- Gera variação diferente de skeleton
- Útil para testar múltiplas opções

#### Uso com Output Customizado
```bash
bash launch/inference/autorig.sh \
  --input models/character.fbx \
  --output final/character_v1.glb \
  --seed 42
```

---

## 5. Estrutura de Arquivos Resultante

```
/home/xandeco/UniRig/
├── results/
│   └── hudymini/
│       ├── skeleton.fbx                # Visualização skeleton
│       ├── predict_skeleton.npz        # Dados skeleton (usado por skin)
│       ├── result_fbx.fbx              # Skin com weights (usado por merge)
│       ├── predict_skin.npz            # Dados skin
│       └── hudymini_rigged.glb         # 🎯 RESULTADO FINAL
├── tmp/
│   ├── hudymini/
│   │   └── raw_data.npz                # Mesh extraído (etapa 1)
│   └── hudymini_skeleton/
│       └── raw_data.npz                # Mesh extraído (etapa 2)
└── /tmp/
    └── autorig_20251106_143052.log     # Log completo
```

---

## 6. Verificações de Qualidade

### 6.1. Validações do Script
- [ ] Exit code de cada comando bash
- [ ] Existência de arquivos intermediários críticos:
  - `predict_skeleton.npz` (antes de skin)
  - `result_fbx.fbx` (antes de merge)
- [ ] Tamanho do arquivo final > 0 bytes
- [ ] Mensagem de erro clara se falhar

### 6.2. Testes Manuais Pós-Implementação
- [ ] Testar com hudymini.glb
- [ ] Testar com seed diferente (99999)
- [ ] Testar com arquivo que não existe (erro esperado)
- [ ] Testar com extensão inválida .txt (erro esperado)
- [ ] Verificar log em `/tmp/autorig_*.log`

---

## 7. Estimativa de Tempo

### Para hudymini.glb (1.2MB)

| Etapa | Tempo | Descrição |
|-------|-------|-----------|
| Extraction | ~5s | Blender extrai mesh para NPZ |
| Skeleton Gen | ~20-30s | GPU gera estrutura óssea |
| Extraction 2 | ~5s | Extrai skeleton FBX |
| Skinning Gen | ~30-45s | GPU calcula pesos |
| Merge | ~5-10s | Blender combina rig + texturas |
| **TOTAL** | **~1-2 min** | Pipeline completo |

GPU: RTX 2060 Super (Turing, SDPA mode, sem Flash Attention)

---

## 8. Troubleshooting

### Erros Possíveis

#### Erro 1: "Arquivo não encontrado"
**Causa**: Path incorreto ou arquivo não existe
**Solução**: Verificar path com `ls -lh <arquivo>`

#### Erro 2: "FlashAttention only supports Ampere"
**Causa**: Configuração ainda com flash=True
**Solução**: Já corrigido nos configs (usar SDPA)

#### Erro 3: "predict_skeleton.npz not found"
**Causa**: Skeleton stage falhou silenciosamente
**Solução**: Checar log da etapa 1, verificar exit code

#### Erro 4: "libEGL warning: Permission denied"
**Causa**: WSL2 sem acesso a /dev/dri/
**Solução**: Já corrigido (backend: open3d)

#### Erro 5: "Segmentation fault" (cosmético)
**Causa**: Blender crash ao final (WSL2)
**Solução**: Ignorar se arquivo foi criado (não afeta resultado)

---

## 9. Melhorias Futuras (Opcional)

### Versão 2.0 (Não Implementado)
- [ ] **Batch mode**: Processar pasta inteira
- [ ] **Pause option**: Pausar após skeleton para edição manual
- [ ] **Cleanup mode**: Limpar arquivos intermediários
- [ ] **Quality presets**: --quality low/medium/high
- [ ] **Resume**: Retomar pipeline de etapa específica
- [ ] **Progress bar**: Barra de progresso visual
- [ ] **Email notification**: Notificar quando completar
- [ ] **Mixamo conversion**: Script adicional para converter para Mixamo

---

## 10. Checklist de Implementação

### Fase 1: Criação do Script
- [ ] Criar arquivo `launch/inference/autorig.sh`
- [ ] Adicionar shebang e comentários
- [ ] Implementar funções auxiliares (log, error_exit, validate)
- [ ] Implementar parsing de argumentos
- [ ] Implementar validação de entrada
- [ ] Implementar chamadas para os 3 scripts

### Fase 2: Testes
- [ ] Tornar executável: `chmod +x autorig.sh`
- [ ] Testar --help
- [ ] Testar com hudymini.glb
- [ ] Verificar arquivos criados
- [ ] Verificar log em /tmp/
- [ ] Testar seed diferente
- [ ] Testar erro intencional (arquivo inexistente)

### Fase 3: Documentação
- [ ] Adicionar exemplo ao README.md
- [ ] Criar este documento de planejamento
- [ ] Documentar troubleshooting conhecido

---

## 11. Exemplo de Execução Esperada

```bash
$ cd ~/UniRig
$ bash launch/inference/autorig.sh --input /home/xandeco/models/hudymini.glb

================================================
       UniRig - Pipeline Automatizado
================================================
Input:  /home/xandeco/models/hudymini.glb
Output: results/hudymini_rigged.glb
Seed:   12345
Log:    /tmp/autorig_20251106_143052.log
================================================

[14:30:52] [1/3] Gerando skeleton...
[14:30:55] Extracting mesh...
[14:31:00] Running skeleton inference...
[14:31:22] ✓ Skeleton generation completado com sucesso

[14:31:22] [2/3] Gerando skinning weights...
[14:31:25] Extracting skeleton mesh...
[14:31:30] Running skin inference...
[14:32:05] ✓ Skinning generation completado com sucesso

[14:32:05] [3/3] Fazendo merge com modelo original...
[14:32:10] Merging rig with textures...
[14:32:15] ✓ Merge completado com sucesso

================================================
✓ Pipeline completado com sucesso!
================================================
Tempo total: 83s
Arquivo final: results/hudymini_rigged.glb
Log salvo em: /tmp/autorig_20251106_143052.log
Tamanho do arquivo: 6.4M
================================================
```

---

## 12. Notas Importantes

### Dependências Críticas
- `predict_skeleton.npz` DEVE existir antes de skin generation
- `result_fbx.fbx` (não `skeleton.fbx`) deve ser usado no merge
- Todos os scripts devem usar mesmo `npz_dir` para compartilhar intermediários

### Limitações Conhecidas
- WSL2: Segmentation faults cosméticos do Blender (não afetam output)
- GPU: RTX 2060 Super requer SDPA (já configurado)
- Tempo: ~2x mais lento que com Flash Attention (aceitável)

### Arquivos Não Devem Ser Deletados
- `predict_skeleton.npz` - usado por skin generation
- `result_fbx.fbx` - usado por merge
- Deletar impede reprocessamento incremental

---

**Documento gerado**: 2025-11-06
**Versão**: 1.0
**Status**: Pronto para implementação
**Próximo passo**: Criar `autorig.sh` conforme especificado
