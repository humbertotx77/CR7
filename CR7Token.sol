// SPDX-License-Identifier: MIT
pragma solidity ^0.8.6;

interface IERC20 {
    function transfer(address recipient, uint256 amount) external returns (bool);
    function transferFrom(address sender, address recipient, uint256 amount) external returns (bool);
}

contract CR7Token {
    string public name = "CR7 Token";
    string public symbol = "CR7";
    uint8 public constant decimals = 0; // 1 CR7 = 1 USD
    uint256 public totalSupply;

    uint256 private constant DECIMALS_FACTOR = 10 ** uint256(decimals);

    mapping(address => uint256) balances;
    mapping(address => mapping(address => uint256)) allowed;

    address public owner;
    address public usdtAddress;

    uint256 public startTime;
    uint256 public expirationTime;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event InitialSupplySet(uint256 supply);
    event USDTAddressUpdated(address usdt);
    event ExchangedUSDTforCR7(address user, uint256 amount);
    event RedeemedCR7forUSDT(address user, uint256 amount);

    constructor() {
        uint256 _initialSupply = 50000; // 50,000 tokens = 50,000 USD
        emit InitialSupplySet(_initialSupply);
        owner = msg.sender;
        totalSupply = _initialSupply * DECIMALS_FACTOR;
        balances[owner] = totalSupply;
        startTime = block.timestamp;
        expirationTime = startTime + (90 days);
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "Solo el owner puede ejecutar esta funcion");
        _;
    }

    modifier onlyWhileActive() {
        require(block.timestamp <= expirationTime, "Contrato expirado");
        _;
    }

    function setUSDTAddress(address _usdt) public onlyOwner {
        require(_usdt != address(0), "Direccion USDT invalida");
        usdtAddress = _usdt;
        emit USDTAddressUpdated(_usdt);
    }

    function exchangeUSDTForCR7(uint256 amount) public onlyWhileActive {
        require(usdtAddress != address(0), "USDT no configurado");
        require(amount > 0, "Monto invalido");
        require(balances[owner] >= amount, "No hay suficientes CR7 tokens");

        // Transferir USDT del usuario al owner
        require(IERC20(usdtAddress).transferFrom(msg.sender, owner, amount), "Transferencia USDT fallida");

        // Transferir CR7 del owner al usuario
        balances[owner] -= amount;
        balances[msg.sender] += amount;

        emit Transfer(owner, msg.sender, amount);
        emit ExchangedUSDTforCR7(msg.sender, amount);
    }

    function redeemCR7ForUSDT(uint256 amount) public onlyWhileActive {
        require(usdtAddress != address(0), "USDT no configurado");
        require(amount > 0, "Monto invalido");
        require(balances[msg.sender] >= amount, "No tienes suficientes CR7");

        // Transferir CR7 del usuario al owner
        balances[msg.sender] -= amount;
        balances[owner] += amount;
        emit Transfer(msg.sender, owner, amount);

        // Transferir USDT del owner al usuario
        require(IERC20(usdtAddress).transfer(msg.sender, amount), "Transferencia USDT fallida");

        emit RedeemedCR7forUSDT(msg.sender, amount);
    }

    function extendExpiration(uint256 additionalDays) public onlyOwner {
        expirationTime += additionalDays * 1 days;
    }

    function balanceOf(address _owner) public view returns (uint256) {
        return balances[_owner];
    }

    function transfer(address _to, uint256 _value) public onlyWhileActive returns (bool) {
        require(_to != address(0), "Direccion invalida");
        require(balances[msg.sender] >= _value, "Saldo insuficiente");

        balances[msg.sender] -= _value;
        balances[_to] += _value;

        emit Transfer(msg.sender, _to, _value);
        return true;
    }

    function approve(address _spender, uint256 _value) public onlyWhileActive returns (bool) {
        require(_value == 0 || allowed[msg.sender][_spender] == 0, "Primero poner a 0 la aprobacion");
        allowed[msg.sender][_spender] = _value;
        emit Approval(msg.sender, _spender, _value);
        return true;
    }

    function increaseAllowance(address _spender, uint256 _addedValue) public returns (bool) {
        allowed[msg.sender][_spender] += _addedValue;
        emit Approval(msg.sender, _spender, allowed[msg.sender][_spender]);
        return true;
    }

    function decreaseAllowance(address _spender, uint256 _subtractedValue) public returns (bool) {
        uint256 oldValue = allowed[msg.sender][_spender];
        if (_subtractedValue > oldValue) {
            allowed[msg.sender][_spender] = 0;
        } else {
            allowed[msg.sender][_spender] = oldValue - _subtractedValue;
        }
        emit Approval(msg.sender, _spender, allowed[msg.sender][_spender]);
        return true;
    }

    function transferFrom(address _from, address _to, uint256 _value) public onlyWhileActive returns (bool) {
        require(_to != address(0), "Direccion invalida");
        require(balances[_from] >= _value, "Saldo insuficiente");
        require(allowed[_from][msg.sender] >= _value, "No autorizado");

        balances[_from] -= _value;
        allowed[_from][msg.sender] -= _value;
        balances[_to] += _value;

        emit Transfer(_from, _to, _value);
        return true;
    }

    function allowance(address _owner, address _spender) public view returns (uint256) {
        return allowed[_owner][_spender];
    }

    function mint(address _to, uint256 _amount) public onlyOwner onlyWhileActive {
        require(_to != address(0), "Direccion invalida");

        uint256 amountWithDecimals = _amount * DECIMALS_FACTOR;
        totalSupply += amountWithDecimals;
        balances[_to] += amountWithDecimals;

        emit Transfer(address(0), _to, amountWithDecimals);
    }

    function burn(uint256 _amount) public onlyWhileActive {
        uint256 amountWithDecimals = _amount * DECIMALS_FACTOR;
        require(balances[msg.sender] >= amountWithDecimals, "Saldo insuficiente");

        balances[msg.sender] -= amountWithDecimals;
        totalSupply -= amountWithDecimals;

        emit Transfer(msg.sender, address(0), amountWithDecimals);
    }

    function burnExpiredTokens() public onlyOwner {
        require(block.timestamp > expirationTime, "Contrato no expirado");
        uint256 remaining = balances[owner];
        require(remaining > 0, "No hay tokens para quemar");

        balances[owner] = 0;
        totalSupply -= remaining;

        emit Transfer(owner, address(0), remaining);
    }
}
