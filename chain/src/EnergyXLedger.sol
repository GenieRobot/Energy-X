// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {ERC1155} from "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract EnergyXLedger is ERC1155, Ownable {
    error NonTransferable();

    event Anchored(bytes32 digest, uint256 at);

    constructor() ERC1155("") Ownable(msg.sender) {}

    function mint(address to, uint256 id, uint256 amount) external onlyOwner {
        _mint(to, id, amount, "");
    }

    function anchor(bytes32 digest) external onlyOwner {
        emit Anchored(digest, block.timestamp);
    }

    function _update(address from, address to, uint256[] memory ids, uint256[] memory values) internal override {
        if (from != address(0)) revert NonTransferable();
        super._update(from, to, ids, values);
    }
}
