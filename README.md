# Índice Chasm

O índice CHASM foi desenvolvido em coautoria por Renato Tibiriçá de Saboya e Otavio Martins Peres, publicado em 2024 na revista Environment and Planning B: Urban Analytics and City Science


# Chasm Calculator para Windows

Plugin para QGIS com instalador das dependencias do sDNA no Windows.

**Autor:** Alencar Cabral e Renato Tibiriçá de Saboya.

**Coautor:** Eduardo Oliveira ([Eduardo7660](https://github.com/Eduardo7660)).

Repositorio: [alencarcabral/chasm](https://github.com/alencarcabral/chasm).

## Instalacao no Windows

1. Instale o QGIS e o complemento **Spreadsheet Layers**.
2. Feche o QGIS.
3. Na pasta do pacote de instalacao, mantenha `install_chasm.bat` junto das
   pastas `Python37` e `Python311-32` e dos instaladores do Python 3.12,
   sDNA Open, sDNA Full e Visual C++ 2008 x64.
4. Execute `vcredist_x64.exe` e depois `install_chasm.bat`. O script solicita
   permissao de administrador e busca o plugin neste repositorio, na branch `main`.
5. Aguarde a conclusao, abra o QGIS e habilite o Chasm Calculator.

Veja tambem [como_instalar.txt](como_instalar.txt).

## Codigo-fonte e dependencias

O repositorio reune o codigo do plugin, o script de instalacao e a documentacao.
O ZIP do codigo-fonte do GitHub nao inclui os runtimes e instaladores locais.
Esses arquivos grandes sao mantidos fora do Git e precisam acompanhar o pacote
de instalacao completo para executar o procedimento acima.

Os creditos estao em [AUTHORS.md](AUTHORS.md). As ferramentas e dependencias de
terceiros mantem seus creditos e licencas originais.
