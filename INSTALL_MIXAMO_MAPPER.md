# Instalação Rápida - UniRig com Mixamo Mapper

**Versão com mapeamento completo de skeleton Mixamo (52 bones + dedos)**

---

## 🚀 Instalação Rápida (Um Comando)

```bash
# Clone e configure automaticamente
git clone https://github.com/VAST-AI-Research/UniRig.git
cd UniRig
bash <(curl -s https://raw.githubusercontent.com/SEU_USUARIO/UniRig/feature/mixamo-mapper-with-fingers/setup_mixamo.sh)
```

---

## 📋 Instalação Manual

### 1. Clone o Repositório

```bash
git clone https://github.com/VAST-AI-Research/UniRig.git
cd UniRig
```

### 2. Adicione os Arquivos do Mixamo Mapper

Baixe os 3 arquivos essenciais:

```bash
# Criar diretórios se não existirem
mkdir -p src/inference
mkdir -p launch/inference

# Baixar scripts
wget -O src/inference/map_to_mixamo.py \
  https://raw.githubusercontent.com/SEU_USUARIO/UniRig/feature/mixamo-mapper-with-fingers/src/inference/map_to_mixamo.py

wget -O launch/inference/autorig.sh \
  https://raw.githubusercontent.com/SEU_USUARIO/UniRig/feature/mixamo-mapper-with-fingers/launch/inference/autorig.sh

wget -O launch/inference/map_mixamo.sh \
  https://raw.githubusercontent.com/SEU_USUARIO/UniRig/feature/mixamo-mapper-with-fingers/launch/inference/map_mixamo.sh

# Dar permissão de execução
chmod +x launch/inference/*.sh
```

### 3. Instale Dependências

```bash
# Instalar requirements padrão do UniRig
pip3 install -r requirements.txt

# Instalar Blender (se não tiver)
sudo apt-get update
sudo apt-get install -y blender
```

### 4. (Opcional) RTX 2060 Fix

Se você tem RTX 2060 (6GB VRAM), aplique as correções de batch size:

```bash
# Baixar configs otimizados
wget -O configs/model/unirig_ar_350m_1024_81920_float32.yaml \
  https://raw.githubusercontent.com/SEU_USUARIO/UniRig/feature/mixamo-mapper-with-fingers/configs/model/unirig_ar_350m_1024_81920_float32.yaml

wget -O configs/model/unirig_skin.yaml \
  https://raw.githubusercontent.com/SEU_USUARIO/UniRig/feature/mixamo-mapper-with-fingers/configs/model/unirig_skin.yaml
```

---

## 🎯 Uso

### Pipeline Completo (Recomendado)

```bash
bash launch/inference/autorig.sh \
  --input /path/to/your/model.glb \
  --mixamo
```

**Output**: `results/model_mixamo.glb` com 55 bones Mixamo (52 + 3 effectors)

### Apenas Mapeamento (Se já tem rig)

```bash
bash launch/inference/map_mixamo.sh \
  --input results/model_rigged.glb \
  --output results/model_mixamo.glb
```

---

## 📦 O Que Você Ganha

### Skeleton Completo:
- ✅ **22 core bones**: Spine, Arms, Legs
- ✅ **30 finger bones**: 5 dedos × 3 falanges × 2 mãos
- ✅ **3 end effectors**: HeadTop_End, RightToe_End, LeftToe_End
- ✅ **Total: 55 bones Mixamo**

### Features:
- ✅ Texturas preservadas (GLB export)
- ✅ Hierarquia anatômica correta
- ✅ Animações de mão funcionam
- ✅ Compatível com Mixamo.com
- ✅ Pipeline automatizado (1 comando)

---

## 🔧 Estrutura dos Arquivos

```
UniRig/
├── src/inference/
│   └── map_to_mixamo.py      # Mapper completo (52 bones)
├── launch/inference/
│   ├── autorig.sh             # Pipeline automatizado
│   ├── map_mixamo.sh          # Wrapper Mixamo
│   ├── generate_skeleton.sh  # (original UniRig)
│   ├── generate_skin.sh       # (original UniRig)
│   └── merge.sh               # (original UniRig)
└── configs/                   # Configs originais + RTX 2060 fixes
```

---

## 📊 Mapeamento dos Dedos

### Right Hand (15 bones):
- **Thumb** (polegar): bone_10-12 → RightHandThumb1-3
- **Index** (indicador): bone_13-15 → RightHandIndex1-3
- **Middle** (médio): bone_16-18 → RightHandMiddle1-3
- **Ring** (anelar): bone_19-21 → RightHandRing1-3
- **Pinky** (mindinho): bone_22-24 → RightHandPinky1-3

### Left Hand (15 bones): Padrão espelhado

---

## ⚡ Performance (RTX 2060 Super)

| Etapa | Tempo |
|-------|-------|
| Skeleton | ~30s |
| Skinning | ~45s |
| Merge | ~10s |
| Mixamo | ~5s |
| **Total** | **~1.5 min** |

---

## 📚 Documentação Completa

- `FINGER_MAPPING_IMPLEMENTATION.md` - Detalhes técnicos
- `ARM_MAPPING_FIX.md` - Correção dos braços
- `MIXAMO_MAPPING_STRATEGIES.md` - Análise de estratégias

---

## 🐛 Troubleshooting

### "bone_X not found"
Verifique se o modelo tem skeleton ArticulationXL (52 bones).

### "Segmentation fault" no final
Normal! É um bug cosmético do Blender WSL2. O arquivo é criado corretamente antes do crash.

### Texturas perdidas
Use `--mixamo` flag no autorig.sh (não nos scripts individuais).

### RTX 2060 Out of Memory
Aplique os fixes de batch size (passo 4).

---

## 🤝 Contribuindo

Se você melhorar algo, abra um Pull Request!

---

## 📝 Créditos

- **UniRig Original**: VAST-AI-Research (SIGGRAPH 2025)
- **Mixamo Mapper + Fingers**: Implementado com Claude Code
- **RTX 2060 Fixes**: Otimizações de memória

---

## 📜 Licença

Mesma do UniRig original (verificar repositório oficial).
