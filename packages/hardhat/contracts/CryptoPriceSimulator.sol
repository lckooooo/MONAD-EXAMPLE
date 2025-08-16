// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19; // 声明Solidity版本

/**
 * @title CryptoPriceSimulator
 * @dev 模拟区块链货币价格、涨跌、交易量等数据的合约。
 *      不依赖 AggregatorV3Interface，数据由授权方提供。
 */
contract CryptoPriceSimulator {

    // ----------- 结构体定义 -----------

    /**
     * @dev CryptoAsset 结构体用于存储每种加密货币的详细数据。
     *      所有金融数值都用 uint256 表示，并假设带有一定的精度（例如 18 位小数），
     *      以避免浮点数问题。前端在显示时需要处理这个精度。
     */
    struct CryptoAsset {
        string symbol;           // 币种符号，例如 "BTC", "ETH"
        uint256 price;           // 当前价格（例如，以 USD 计），假设 18 位小数
        int256 priceChange24h;   // 24小时价格变动（绝对值），正数表示上涨，负数表示下跌，假设 18 位小数
        uint256 priceChangePercent24h; // 24小时价格变动百分比，例如 100 表示 1.00%
        uint256 volume24h;       // 24小时交易量（以 USD 计），假设 18 位小数
        uint256 marketCap;       // 市值（以 USD 计），假设 18 位小数
        uint256 lastUpdated;     // 最后一次更新时间戳 (Unix timestamp)
    }

    // ----------- 状态变量 -----------

    address public owner; // 合约所有者，拥有最高权限

    // 映射：币种符号 (e.g., "BTC") 到 CryptoAsset 结构体
    mapping(string => CryptoAsset) public cryptoAssets;

    // 映射：授权的数据提供者地址 => 是否有权限
    mapping(address => bool) public authorizedDataProviders;

    // ----------- 事件定义 -----------

    /**
     * @dev 当某个加密货币的数据被更新时触发。
     * @param symbol 币种符号。
     * @param price 新价格。
     * @param priceChange24h 新的24小时价格变动。
     * @param volume24h 新的24小时交易量。
     * @param lastUpdated 更新时间戳。
     */
    event CryptoDataUpdated(
        string indexed symbol,
        uint256 price,
        int256 priceChange24h,
        uint256 volume24h,
        uint256 lastUpdated
    );

    /**
     * @dev 当一个新的数据提供者被授权时触发。
     * @param provider 被授权的地址。
     */
    event DataProviderAuthorized(address indexed provider);

    /**
     * @dev 当某个数据提供者的授权被撤销时触发。
     * @param provider 被撤销授权的地址。
     */
    event DataProviderRevoked(address indexed provider);

    // ----------- 修饰符 -----------

    /**
     * @dev 限制只有合约所有者才能调用。
     */
    modifier onlyOwner() {
        require(msg.sender == owner, "CryptoPriceSimulator: Not contract owner");
        _;
    }

    /**
     * @dev 限制只有授权的数据提供者才能调用。
     */
    modifier onlyAuthorizedDataProvider() {
        require(authorizedDataProviders[msg.sender], "CryptoPriceSimulator: Not an authorized data provider");
        _;
    }

    // ----------- 构造函数 -----------

    /**
     * @dev 构造函数，部署时设置合约所有者，并默认授权所有者为数据提供者。
     */
    constructor() {
        owner = msg.sender;
        authorizedDataProviders[msg.sender] = true; // 默认所有者可以更新数据

        // 初始化一些模拟数据（可选，可以在部署后通过 updateCryptoData 手动添加）
        _initializeDefaultCryptoData();
    }

    // ----------- 管理员函数 -----------

    /**
     * @dev 授权一个地址作为数据提供者。只有所有者可以调用。
     * @param _provider 要授权的地址。
     */
    function authorizeDataProvider(address _provider) public onlyOwner {
        require(_provider != address(0), "CryptoPriceSimulator: Invalid address");
        require(!authorizedDataProviders[_provider], "CryptoPriceSimulator: Provider already authorized");
        authorizedDataProviders[_provider] = true;
        emit DataProviderAuthorized(_provider);
    }

    /**
     * @dev 撤销一个地址的数据提供者权限。只有所有者可以调用。
     * @param _provider 要撤销权限的地址。
     */
    function revokeDataProvider(address _provider) public onlyOwner {
        require(_provider != address(0), "CryptoPriceSimulator: Invalid address");
        // 不允许撤销所有者自己的数据提供者权限，除非有特殊逻辑处理
        require(_provider != owner, "CryptoPriceSimulator: Cannot revoke owner's data provider access via this function");
        require(authorizedDataProviders[_provider], "CryptoPriceSimulator: Provider not authorized");
        authorizedDataProviders[_provider] = false;
        emit DataProviderRevoked(_provider);
    }

    // ----------- 数据更新函数 -----------

    /**
     * @dev 更新单个加密货币的数据。只有授权的数据提供者可以调用。
     *      前端在调用此函数前需要将价格、交易量等转换为合约期望的精度。
     * @param _symbol 币种符号。
     * @param _price 当前价格，例如 50000 * 10**18 表示 \$50000。
     * @param _priceChange24h 24小时价格变动，例如 500 * 10**18 表示上涨 \$500；-500 * 10**18 表示下跌 \$500。
     * @param _priceChangePercent24h 24小时价格变动百分比，例如 100 表示 1.00%；-50 表示 -0.50%。
     *                                 注意：这里为了简化，使用整数，前端需要处理小数点。
     * @param _volume24h 24小时交易量，例如 1000000000 * 10**18 表示 \$10亿。
     * @param _marketCap 市值，例如 1000000000000 * 10**18 表示 \$1万亿。
     */
    function updateCryptoData(
        string memory _symbol,
        uint256 _price,
        int256 _priceChange24h,
        uint256 _priceChangePercent24h,
        uint256 _volume24h,
        uint256 _marketCap
    ) public onlyAuthorizedDataProvider {
        require(bytes(_symbol).length > 0, "CryptoPriceSimulator: Symbol cannot be empty");

        cryptoAssets[_symbol] = CryptoAsset({
            symbol: _symbol,
            price: _price,
            priceChange24h: _priceChange24h,
            priceChangePercent24h: _priceChangePercent24h,
            volume24h: _volume24h,
            marketCap: _marketCap,
            lastUpdated: block.timestamp
        });

        emit CryptoDataUpdated(
            _symbol,
            _price,
            _priceChange24h,
            _volume24h,
            block.timestamp
        );
    }

    // ----------- 数据查询函数 (供前端调用) -----------

    /**
     * @dev 获取某个币种的完整模拟数据。
     * @param _symbol 币种符号。
     * @return CryptoAsset 结构体包含所有数据。
     */
    function getCryptoData(string memory _symbol) public view returns (CryptoAsset memory) {
        return cryptoAssets[_symbol];
    }

    /**
     * @dev 获取某个币种的当前价格。
     * @param _symbol 币种符号。
     * @return price 价格（带精度）。
     */
    function getPrice(string memory _symbol) public view returns (uint256 price) {
        return cryptoAssets[_symbol].price;
    }

    /**
     * @dev 获取某个币种的24小时价格变动（绝对值）。
     * @param _symbol 币种符号。
     * @return priceChange24h 价格变动（带精度）。
     */
    function getPriceChange24h(string memory _symbol) public view returns (int256 priceChange24h) {
        return cryptoAssets[_symbol].priceChange24h;
    }

    /**
     * @dev 获取某个币种的24小时价格变动百分比。
     * @param _symbol 币种符号。
     * @return priceChangePercent24h 价格变动百分比。
     */
    function getPriceChangePercent24h(string memory _symbol) public view returns (uint256 priceChangePercent24h) {
        return cryptoAssets[_symbol].priceChangePercent24h;
    }

    /**
     * @dev 获取某个币种的24小时交易量。
     * @param _symbol 币种符号。
     * @return volume24h 交易量（带精度）。
     */
    function getVolume24h(string memory _symbol) public view returns (uint256 volume24h) {
        return cryptoAssets[_symbol].volume24h;
    }

    /**
     * @dev 获取某个币种的市值。
     * @param _symbol 币种符号。
     * @return marketCap 市值（带精度）。
     */
    function getMarketCap(string memory _symbol) public view returns (uint256 marketCap) {
        return cryptoAssets[_symbol].marketCap;
    }

    /**
     * @dev 获取某个币种的最后更新时间。
     * @param _symbol 币种符号。
     * @return lastUpdated 时间戳。
     */
    function getLastUpdated(string memory _symbol) public view returns (uint256 lastUpdated) {
        return cryptoAssets[_symbol].lastUpdated;
    }

    // ----------- 内部辅助函数 -----------

    /**
     * @dev 内部函数，用于在构造函数中初始化一些默认的加密货币数据。
     *      这些数据仅作为示例，实际应用中应由外部数据源提供。
     */
    function _initializeDefaultCryptoData() internal {
        // 假设所有价格和交易量都以 10^18 作为小数位精度（就像 ETH 的 wei）
        // 1 ETH = 1 * 10^18 wei

        // 初始化 BTC (比特币)
        updateCryptoData(
            "BTC",
            65000 * 10**18,   // 价格：\$65,000
            500 * 10**18,     // 24h变动：上涨 \$500
            77,               // 24h变动百分比：0.77%
            30_000_000_000 * 10**18, // 24h交易量：\$300亿
            1_280_000_000_000 * 10**18 // 市值：\$1.28万亿
        );

        // 初始化 ETH (以太坊)
        updateCryptoData(
            "ETH",
            3500 * 10**18,    // 价格：\$3,500
            -100 * 10**18,    // 24h变动：下跌 \$100
            285,              // 24h变动百分比：2.85% (负数表示下跌)
            15_000_000_000 * 10**18, // 24h交易量：\$150亿
            420_000_000_000 * 10**18 // 市值：\$4200亿
        );

        // 初始化 ADA (卡尔达诺)
        updateCryptoData(
            "ADA",
            0.65 * 10**18,    // 价格：\$0.65
            0.02 * 10**18,    // 24h变动：上涨 \$0.02
            310,              // 24h变动百分比：3.10%
            500_000_000 * 10**18, // 24h交易量：\$5亿
            23_000_000_000 * 10**18 // 市值：\$230亿
        );
    }
}
