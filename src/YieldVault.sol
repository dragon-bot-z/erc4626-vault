// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Vault, IERC20} from "./Vault.sol";

/**
 * @title YieldVault
 * @notice ERC-4626 vault with simulated yield accrual
 * @dev Demonstrates how yield is reflected in share price
 *
 * In a real implementation, yield would come from:
 * - Lending protocols (Aave, Compound)
 * - Staking rewards
 * - LP fees
 * - Options premiums
 *
 * Here we simulate it with an owner-controlled yield injection.
 */
contract YieldVault is Vault {
    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/

    event YieldAccrued(uint256 amount);
    event StrategyHarvested(uint256 profit);

    /*//////////////////////////////////////////////////////////////
                               STORAGE
    //////////////////////////////////////////////////////////////*/

    address public owner;
    uint256 public lastHarvestTime;

    /// @notice Simulated APY in basis points (e.g., 500 = 5%)
    uint256 public targetAPY;

    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    constructor(IERC20 _asset, string memory _name, string memory _symbol, uint256 _targetAPY)
        Vault(_asset, _name, _symbol)
    {
        owner = msg.sender;
        targetAPY = _targetAPY;
        lastHarvestTime = block.timestamp;
    }

    /*//////////////////////////////////////////////////////////////
                            YIELD MECHANICS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Simulate yield accrual (owner only)
     * @dev In production, this would be called by a keeper after harvesting
     * @param amount Amount of yield to inject
     */
    function accrueYield(uint256 amount) external {
        require(msg.sender == owner, "Only owner");

        // Transfer yield into vault
        asset.transferFrom(msg.sender, address(this), amount);

        emit YieldAccrued(amount);
    }

    /**
     * @notice Simulate auto-compound harvest
     * @dev Calculates yield based on time elapsed and target APY
     */
    function harvest() external returns (uint256 profit) {
        uint256 timeElapsed = block.timestamp - lastHarvestTime;
        if (timeElapsed == 0) return 0;

        // Calculate yield: principal * (APY / 10000) * (timeElapsed / 365 days)
        uint256 principal = totalAssets();
        profit = (principal * targetAPY * timeElapsed) / (10000 * 365 days);

        if (profit > 0) {
            // In real vault: harvest from strategy
            // Here: owner must have pre-approved yield tokens
            asset.transferFrom(owner, address(this), profit);

            lastHarvestTime = block.timestamp;
            emit StrategyHarvested(profit);
        }
    }

    /**
     * @notice Get current share price (scaled by 1e18)
     */
    function sharePrice() external view returns (uint256) {
        uint256 supply = totalSupply;
        if (supply == 0) return 1e18;
        return (totalAssets() * 1e18) / supply;
    }

    /**
     * @notice Update target APY
     */
    function setTargetAPY(uint256 _targetAPY) external {
        require(msg.sender == owner, "Only owner");
        targetAPY = _targetAPY;
    }
}
