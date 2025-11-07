#!/bin/bash
# Setup script for UniRig with Mixamo Mapper
# Auto-installs all dependencies and Mixamo mapper files

set -e

CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}       UniRig + Mixamo Mapper - Instalação Automática${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo ""

# 1. Verificar se está no diretório correto
if [[ ! -f "requirements.txt" ]] || [[ ! -d "src/system" ]]; then
    echo -e "${RED}Erro: Execute este script do diretório raiz do UniRig${NC}"
    echo -e "${YELLOW}  cd /path/to/UniRig && bash setup_mixamo.sh${NC}"
    exit 1
fi

# 2. Instalar dependências Python
echo -e "${YELLOW}[1/5] Instalando dependências Python...${NC}"
pip3 install -r requirements.txt

# 3. Verificar/Instalar Blender
echo -e "${YELLOW}[2/5] Verificando Blender...${NC}"
if ! command -v blender &> /dev/null; then
    echo -e "${YELLOW}  Blender não encontrado. Instalando...${NC}"
    sudo apt-get update
    sudo apt-get install -y blender
else
    echo -e "${GREEN}  ✓ Blender já instalado${NC}"
fi

# 4. Instalar Git LFS (se não tiver)
echo -e "${YELLOW}[3/5] Verificando Git LFS...${NC}"
if ! command -v git-lfs &> /dev/null; then
    echo -e "${YELLOW}  Git LFS não encontrado. Instalando...${NC}"
    sudo apt-get install -y git-lfs
    git lfs install
else
    echo -e "${GREEN}  ✓ Git LFS já instalado${NC}"
fi

# 5. Baixar modelos pré-treinados
echo -e "${YELLOW}[4/5] Baixando modelos pré-treinados...${NC}"
if [[ ! -d ".cache/huggingface" ]]; then
    echo -e "${YELLOW}  Executando download.py...${NC}"
    python3 -m src.inference.download
else
    echo -e "${GREEN}  ✓ Modelos já baixados${NC}"
fi

# 6. Verificar se os arquivos do Mixamo Mapper existem
echo -e "${YELLOW}[5/5] Verificando Mixamo Mapper...${NC}"

NEED_DOWNLOAD=false

if [[ ! -f "src/inference/map_to_mixamo.py" ]]; then
    echo -e "${YELLOW}  map_to_mixamo.py não encontrado${NC}"
    NEED_DOWNLOAD=true
fi

if [[ ! -f "launch/inference/autorig.sh" ]]; then
    echo -e "${YELLOW}  autorig.sh não encontrado${NC}"
    NEED_DOWNLOAD=true
fi

if [[ ! -f "launch/inference/map_mixamo.sh" ]]; then
    echo -e "${YELLOW}  map_mixamo.sh não encontrado${NC}"
    NEED_DOWNLOAD=true
fi

if [[ "$NEED_DOWNLOAD" == "true" ]]; then
    echo -e "${RED}═══════════════════════════════════════════════════════════════${NC}"
    echo -e "${RED}ATENÇÃO: Arquivos do Mixamo Mapper não encontrados!${NC}"
    echo -e "${RED}═══════════════════════════════════════════════════════════════${NC}"
    echo ""
    echo -e "${YELLOW}Este é um clone do UniRig original sem o Mixamo Mapper.${NC}"
    echo ""
    echo -e "${CYAN}Para instalar o Mixamo Mapper, você precisa:${NC}"
    echo ""
    echo -e "${GREEN}1. Clonar o fork com Mixamo Mapper:${NC}"
    echo -e "   git clone https://github.com/SEU_USUARIO/UniRig.git UniRig-Mixamo"
    echo -e "   cd UniRig-Mixamo"
    echo -e "   git checkout feature/mixamo-mapper-with-fingers"
    echo ""
    echo -e "${GREEN}2. OU baixar os arquivos manualmente:${NC}"
    echo -e "   wget -O src/inference/map_to_mixamo.py [URL]"
    echo -e "   wget -O launch/inference/autorig.sh [URL]"
    echo -e "   wget -O launch/inference/map_mixamo.sh [URL]"
    echo ""
    echo -e "${GREEN}3. OU copiar de um diretório local:${NC}"
    echo -e "   Se você já tem os arquivos em outro lugar:"
    echo -e "   cp /path/to/map_to_mixamo.py src/inference/"
    echo -e "   cp /path/to/autorig.sh launch/inference/"
    echo -e "   cp /path/to/map_mixamo.sh launch/inference/"
    echo -e "   chmod +x launch/inference/*.sh"
    echo ""
    echo -e "${YELLOW}Após adicionar os arquivos, execute novamente:${NC}"
    echo -e "   bash setup_mixamo.sh"
    echo ""
    exit 1
else
    echo -e "${GREEN}  ✓ Mixamo Mapper instalado!${NC}"

    # Verificar permissões
    chmod +x launch/inference/autorig.sh
    chmod +x launch/inference/map_mixamo.sh
fi

# 7. Sucesso!
echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}✓✓✓ Instalação Completa! ✓✓✓${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
echo ""
echo -e "${CYAN}🎯 COMO USAR:${NC}"
echo ""
echo -e "${YELLOW}Pipeline completo (recomendado):${NC}"
echo -e "  bash launch/inference/autorig.sh --input /path/to/model.glb --mixamo"
echo ""
echo -e "${YELLOW}Ver ajuda:${NC}"
echo -e "  bash launch/inference/autorig.sh --help"
echo ""
echo -e "${CYAN}📁 OUTPUT:${NC}"
echo -e "  results/model_mixamo.glb  (55 bones Mixamo com texturas)"
echo ""
echo -e "${CYAN}⚡ TEMPO ESTIMADO:${NC}"
echo -e "  ~1-2 minutos por modelo (RTX 2060 Super)"
echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
